"""#29 A15. Native Windows RTX 5060 Ti Vulkan Forward+ benchmark, soak & stress orchestrator.

Runs the exact verified release CivicPulse.pck via pinned Windows Godot 4.7.2
(and verifies the literal CivicPulse.exe binary in release-startup mode), capturing:
  - Per-frame total wall time (p50/p95/p99/p99.9/max, nearest rank, all outliers kept)
  - Phase split: journal_poll_us, kernel_advance_us, presentation_us, render_cpu_ms, render_gpu_ms
  - Render counters: draw calls, primitives, objects, nodes, static memory, VRAM
  - External Windows telemetry: WorkingSet, PrivateBytes, PageFaultCount (Win32 psapi),
    plus single-process nvidia-smi GPU util, VRAM MiB, temp C, power W, SM clock MHz
  - Explicit slow-frame event log (>50ms warning, >100ms A15 failure) with memory & host deltas
  - Exact U-14 golden state and ordered-event digest verification on every completed run
"""
import argparse
import csv
from datetime import datetime
import hashlib
import json
import os
from pathlib import Path
import shutil
import statistics
import subprocess
import sys
import tempfile

try:
    import native_metrics as nm
except ImportError:
    from tests.load import native_metrics as nm


HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]


def default_win_work_base():
    env_dir = os.environ.get("USS_WIN_WORK_DIR")
    if env_dir:
        return Path(env_dir)
    if sys.platform == "win32":
        return Path(tempfile.gettempdir()) / "uss-native-bench"
    win_tmp = subprocess.run(
        ["powershell.exe", "-NoProfile", "-Command", "[System.IO.Path]::GetTempPath()"],
        stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        check=True,
    ).stdout.strip()
    wsl_tmp = subprocess.run(
        ["wslpath", "-u", win_tmp],
        stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        check=True,
    ).stdout.strip()
    return Path(wsl_tmp) / "uss-native-bench"


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1024 * 1024), b""):
            h.update(block)
    return h.hexdigest()


def to_win_path(path):
    p = Path(path).resolve()
    if sys.platform == "win32":
        return str(p)
    result = subprocess.run(
        ["wslpath", "-w", str(p)],
        check=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        stdin=subprocess.DEVNULL,
    )
    return result.stdout.strip()


def run_ps(script_path_win, extra_args=(), timeout=3600):
    ps = "powershell.exe" if sys.platform != "win32" else "powershell"
    cmd = [ps, "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", script_path_win, *extra_args]
    return subprocess.run(
        cmd,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        timeout=timeout,
    )


def verify_pinned_binary(path, expected_name):
    lock = json.loads((ROOT / "contracts/build-lock.json").read_text(encoding="utf-8"))
    pins = lock["engine"]["binaries_sha256"]
    if expected_name not in pins:
        raise ValueError(f"no build-lock pin for {expected_name}")
    actual = sha256_file(path)
    if actual != pins[expected_name]:
        raise ValueError(f"SHA-256 mismatch for {path}: got {actual}, expected {pins[expected_name]}")
    return actual


PS_RUNNER_SCRIPT = r"""
param(
    [Parameter(Mandatory=$true)][string]$ExePath,
    [Parameter(Mandatory=$true)][string]$ArgsJsonPath,
    [Parameter(Mandatory=$true)][string]$WorkDir,
    [Parameter(Mandatory=$true)][string]$ProcTelPath,
    [Parameter(Mandatory=$true)][string]$GpuTelPath,
    [Parameter(Mandatory=$true)][string]$HostInfoPath,
    [int]$SampleMs = 2000
)
$ErrorActionPreference = "Stop"

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;

public static class PsapiMem {
    [StructLayout(LayoutKind.Sequential)]
    public struct PROCESS_MEMORY_COUNTERS_EX {
        public uint cb;
        public uint PageFaultCount;
        public UIntPtr PeakWorkingSetSize;
        public UIntPtr WorkingSetSize;
        public UIntPtr QuotaPeakPagedPoolUsage;
        public UIntPtr QuotaPagedPoolUsage;
        public UIntPtr QuotaPeakNonPagedPoolUsage;
        public UIntPtr QuotaNonPagedPoolUsage;
        public UIntPtr PagefileUsage;
        public UIntPtr PeakPagefileUsage;
        public UIntPtr PrivateUsage;
    }

    [DllImport("psapi.dll", SetLastError = true)]
    public static extern bool GetProcessMemoryInfo(
        IntPtr hProcess,
        out PROCESS_MEMORY_COUNTERS_EX counters,
        uint size
    );

    public static bool TryRead(IntPtr handle, out uint pf, out ulong ws, out ulong peakWs, out ulong priv) {
        PROCESS_MEMORY_COUNTERS_EX c = new PROCESS_MEMORY_COUNTERS_EX();
        c.cb = (uint)Marshal.SizeOf(typeof(PROCESS_MEMORY_COUNTERS_EX));
        if (GetProcessMemoryInfo(handle, out c, c.cb)) {
            pf = c.PageFaultCount;
            ws = c.WorkingSetSize.ToUInt64();
            peakWs = c.PeakWorkingSetSize.ToUInt64();
            priv = c.PrivateUsage.ToUInt64();
            return true;
        }
        pf = 0; ws = 0; peakWs = 0; priv = 0;
        return false;
    }

    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern uint SetThreadExecutionState(uint esFlags);
}
"@

# Capture static host snapshot once before launching the benchmark process.
$cpu = Get-CimInstance Win32_Processor | Select-Object -First 1 Name,NumberOfCores,NumberOfLogicalProcessors,MaxClockSpeed
$cs = Get-CimInstance Win32_ComputerSystem | Select-Object -First 1 TotalPhysicalMemory
$os = Get-CimInstance Win32_OperatingSystem | Select-Object -First 1 Caption,Version,BuildNumber
$gpus = @(Get-CimInstance Win32_VideoController | ForEach-Object {
    [ordered]@{
        name = $_.Name
        driver_version = $_.DriverVersion
        width = $_.CurrentHorizontalResolution
        height = $_.CurrentVerticalResolution
        refresh_hz = $_.CurrentRefreshRate
    }
})
$nvInfo = ""
try {
    $nvInfo = (& nvidia-smi --query-gpu=name,driver_version,memory.total,temperature.gpu,power.draw,clocks.current.sm --format=csv,noheader 2>$null) -join "`n"
} catch {}
$hostInfo = [ordered]@{
    cpu = [ordered]@{
        name = $cpu.Name
        cores = $cpu.NumberOfCores
        logical = $cpu.NumberOfLogicalProcessors
        max_mhz = $cpu.MaxClockSpeed
    }
    total_ram_bytes = [int64]$cs.TotalPhysicalMemory
    os_caption = $os.Caption
    os_version = $os.Version
    os_build = $os.BuildNumber
    video_controllers = $gpus
    nvidia_smi_initial = $nvInfo
}
$hostInfo | ConvertTo-Json -Depth 5 | Set-Content -Path $HostInfoPath -Encoding UTF8

# Isolated fresh profile directories.
$appData = Join-Path $WorkDir "appdata"
$localAppData = Join-Path $WorkDir "localappdata"
New-Item -ItemType Directory -Force -Path $appData, $localAppData | Out-Null

$argList = @(Get-Content -Raw -Path $ArgsJsonPath | ConvertFrom-Json)

$nvProc = $null
$proc = $null
$telWriter = $null
$exitCode = 1
$elapsedTotal = 0
$startLocalStr = (Get-Date).ToString("yyyy/MM/dd HH:mm:ss.fff")
$keepAwake = $false
try {
    # Prevent unattended Windows display/audio standby from invalidating WASAPI mid-soak.
    try {
        [PsapiMem]::SetThreadExecutionState([uint32]0x80000003) | Out-Null
        $keepAwake = $true
    } catch {}
    # Start single persistent nvidia-smi loop redirected to file (flushes immediately, zero per-sample spawns).
    try {
        $nvProc = Start-Process -FilePath "nvidia-smi" -ArgumentList `
            "--query-gpu=timestamp,utilization.gpu,utilization.memory,memory.used,memory.total,temperature.gpu,power.draw,clocks.current.sm", `
            "--format=csv,noheader,nounits", `
            "--loop-ms=$SampleMs" `
            -NoNewWindow -RedirectStandardOutput $GpuTelPath -PassThru
    } catch {}

    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $ExePath
    $psi.UseShellExecute = $false
    $psi.EnvironmentVariables["APPDATA"] = $appData
    $psi.EnvironmentVariables["LOCALAPPDATA"] = $localAppData
    $quoted = $argList | ForEach-Object {
        if ($_ -match '[\s"]') { '"' + ($_ -replace '"', '\"') + '"' } else { $_ }
    }
    $psi.Arguments = ($quoted -join " ")

    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $startLocalStr = (Get-Date).ToString("yyyy/MM/dd HH:mm:ss.fff")
    $proc = [System.Diagnostics.Process]::Start($psi)

    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    $telWriter = [System.IO.StreamWriter]::new($ProcTelPath, $false, $utf8NoBom)
    $telWriter.WriteLine("unix_ms,local_ts,elapsed_ms,working_set_bytes,peak_working_set_bytes,private_bytes,page_faults,cpu_ms")
    while (-not $proc.HasExited) {
        try {
            $proc.Refresh()
            [uint32]$pf = 0; [uint64]$ws = 0; [uint64]$pws = 0; [uint64]$priv = 0
            if ([PsapiMem]::TryRead($proc.Handle, [ref]$pf, [ref]$ws, [ref]$pws, [ref]$priv)) {
                $nowUnixMs = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
                $nowTs = (Get-Date).ToString("yyyy/MM/dd HH:mm:ss.fff")
                $cpuMs = [int64]$proc.TotalProcessorTime.TotalMilliseconds
                $telWriter.WriteLine("$nowUnixMs,$nowTs,$($sw.ElapsedMilliseconds),$ws,$pws,$priv,$pf,$cpuMs")
            }
        } catch {}
        Start-Sleep -Milliseconds $SampleMs
    }
    $proc.WaitForExit()
    $elapsedTotal = $sw.ElapsedMilliseconds
    $exitCode = $proc.ExitCode
} finally {
    if ($null -ne $telWriter) {
        try { $telWriter.Flush() } catch {}
        try { $telWriter.Close() } catch {}
        try { $telWriter.Dispose() } catch {}
    }
    if ($null -ne $proc) {
        try {
            if (-not $proc.HasExited) { $proc.Kill() }
            $proc.WaitForExit(3000) | Out-Null
        } catch {}
        try { $proc.Dispose() } catch {}
    }
    if ($null -ne $nvProc) {
        try {
            if (-not $nvProc.HasExited) { $nvProc.Kill() }
            $nvProc.WaitForExit(3000) | Out-Null
        } catch {}
        try { $nvProc.Dispose() } catch {}
    }
    if ($keepAwake) {
        try { [PsapiMem]::SetThreadExecutionState([uint32]0x80000000) | Out-Null } catch {}
    }
}

Write-Output ("RUNNER_DONE exit={0} elapsed_ms={1} start_local={2}" -f $exitCode, $elapsedTotal, ($startLocalStr -replace ' ','T'))
exit $exitCode
"""


PS_STARTUP_SCRIPT = r"""
param(
    [Parameter(Mandatory=$true)][string]$ExePath,
    [Parameter(Mandatory=$true)][string]$WorkDir,
    [int]$Runs = 5,
    [int]$GpuIndex = 0,
    [string]$Resolution = "2560x1440",
    [switch]$High
)
$ErrorActionPreference = "Stop"
$results = @()
for ($i = 0; $i -lt $Runs; $i++) {
    $runDir = Join-Path $WorkDir ("startup_" + $i)
    $appData = Join-Path $runDir "appdata"
    $localAppData = Join-Path $runDir "localappdata"
    $logFile = Join-Path $runDir "godot.log"
    New-Item -ItemType Directory -Force -Path $appData, $localAppData | Out-Null

    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $ExePath
    $psi.UseShellExecute = $false
    $psi.EnvironmentVariables["APPDATA"] = $appData
    $psi.EnvironmentVariables["LOCALAPPDATA"] = $localAppData
    $userArgs = if ($High) { "-- --operations --high" } else { "-- --operations" }
    $psi.Arguments = "--rendering-driver vulkan --gpu-index $GpuIndex --resolution $Resolution --quit-after 10 --log-file `"$logFile`" $userArgs"

    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $proc = $null
    $readyMs = -1.0
    $exitCode = 1
    try {
        $proc = [System.Diagnostics.Process]::Start($psi)
        while (-not $proc.HasExited) {
            if ($readyMs -lt 0 -and (Test-Path $logFile)) {
                try {
                    $fs = [System.IO.File]::Open($logFile, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
                    $sr = New-Object System.IO.StreamReader($fs)
                    $txt = $sr.ReadToEnd()
                    $sr.Close()
                    $fs.Close()
                    if ($txt -match "READY Civic Pulse [a-f0-9]{64}") {
                        $readyMs = [math]::Round($sw.Elapsed.TotalMilliseconds, 3)
                    }
                } catch {}
            }
            Start-Sleep -Milliseconds 5
        }
        $proc.WaitForExit()
        $exitCode = $proc.ExitCode
    } finally {
        if ($null -ne $proc) {
            try {
                if (-not $proc.HasExited) { $proc.Kill() }
                $proc.WaitForExit(3000) | Out-Null
            } catch {}
            try { $proc.Dispose() } catch {}
        }
    }
    $totalMs = [math]::Round($sw.Elapsed.TotalMilliseconds, 3)
    if ($readyMs -lt 0 -and (Test-Path $logFile)) {
        $txt = Get-Content -Raw -Path $logFile
        if ($txt -match "READY Civic Pulse [a-f0-9]{64}") {
            $readyMs = $totalMs
        }
    }
    $results += [ordered]@{
        run = $i
        exit_code = $exitCode
        ready_ms = $readyMs
        total_ms = $totalMs
        log_file = $logFile
    }
}
$results | ConvertTo-Json -Depth 4 | Set-Content -Path (Join-Path $WorkDir "startup_runs.json") -Encoding UTF8
"""


def _parse_float(val):
    try:
        return float(val.strip())
    except (ValueError, AttributeError):
        return None


def _parse_local_ms(ts_str):
    cleaned = ts_str.strip().replace("T", " ")
    try:
        dt = datetime.strptime(cleaned, "%Y/%m/%d %H:%M:%S.%f")
        return int(dt.timestamp() * 1000)
    except ValueError:
        return None


def merge_host_telemetry(proc_csv_path, gpu_csv_path, start_local_ms):
    gpu_rows = []
    if gpu_csv_path.exists():
        for raw in gpu_csv_path.read_text(encoding="utf-8", errors="replace").splitlines():
            parts = [p.strip() for p in raw.split(",")]
            if len(parts) < 8:
                continue
            ts_ms = _parse_local_ms(parts[0])
            if ts_ms is None:
                continue
            gpu_rows.append({
                "ts_ms": ts_ms,
                "elapsed_ms": max(0, ts_ms - start_local_ms) if start_local_ms else 0,
                "gpu_util_pct": _parse_float(parts[1]),
                "gpu_mem_util_pct": _parse_float(parts[2]),
                "gpu_vram_mib": _parse_float(parts[3]),
                "gpu_vram_total_mib": _parse_float(parts[4]),
                "gpu_temp_c": _parse_float(parts[5]),
                "gpu_power_w": _parse_float(parts[6]),
                "gpu_clock_mhz": _parse_float(parts[7]),
            })

    samples = []
    if proc_csv_path.exists():
        with proc_csv_path.open(newline="", encoding="utf-8-sig") as f:
            for row in csv.DictReader(f):
                ts_ms = _parse_local_ms(row["local_ts"]) or 0
                unix_raw = row.get("unix_ms")
                entry = {
                    "unix_ms": int(unix_raw) if unix_raw not in (None, "") else None,
                    "local_ts": row["local_ts"],
                    "elapsed_ms": int(row["elapsed_ms"]),
                    "working_set_bytes": int(row["working_set_bytes"]),
                    "peak_working_set_bytes": int(row["peak_working_set_bytes"]),
                    "private_bytes": int(row["private_bytes"]),
                    "page_faults": int(row["page_faults"]),
                    "cpu_ms": int(row["cpu_ms"]),
                }
                if gpu_rows and ts_ms:
                    nearest = min(gpu_rows, key=lambda g: abs(g["ts_ms"] - ts_ms))
                    for k in ("gpu_util_pct", "gpu_mem_util_pct", "gpu_vram_mib",
                              "gpu_vram_total_mib", "gpu_temp_c", "gpu_power_w", "gpu_clock_mhz"):
                        entry[k] = nearest[k]
                samples.append(entry)
    elif gpu_rows:
        samples = gpu_rows
    return samples


def _assert_outside_repo(path, label):
    resolved = Path(path).resolve()
    if resolved == ROOT or ROOT in resolved.parents:
        raise ValueError(f"Refusing to write {label} inside Git repository: {resolved}")
    return resolved


def _prepare_work_dir(out_dir, win_work):
    out = _assert_outside_repo(out_dir, "private artifacts")
    if out.exists() and any(out.iterdir()):
        raise ValueError(f"Output directory already exists and is non-empty: {out}")

    # Validate work dir BEFORE creating directories so rejected inputs leave zero side effects.
    if win_work:
        work = _assert_outside_repo(win_work, "Windows work directory")
        if work.exists() and any(work.iterdir()):
            raise ValueError(f"Windows work directory already exists and is non-empty: {work}")
        out.mkdir(parents=True, exist_ok=True)
        work.mkdir(parents=True, exist_ok=True)
    elif str(out).startswith("/mnt/"):
        out.mkdir(parents=True, exist_ok=True)
        work = out / "_winwork"
        work.mkdir(parents=True, exist_ok=True)
    else:
        base = _assert_outside_repo(default_win_work_base(), "Windows work base directory")
        out.mkdir(parents=True, exist_ok=True)
        base.mkdir(parents=True, exist_ok=True)
        work = Path(tempfile.mkdtemp(prefix=f"work-{out.name}-", dir=base))
    return out, work


def _parse_runner_footer(stdout):
    start_local_ms = 0
    for line in stdout.splitlines():
        if line.startswith("RUNNER_DONE "):
            for tok in line.split()[1:]:
                k, _, v = tok.partition("=")
                if k == "start_local":
                    start_local_ms = _parse_local_ms(v) or 0
    return start_local_ms


def _verify_godot_exe(godot_path, allow_unpinned):
    if allow_unpinned:
        return sha256_file(godot_path)
    name = godot_path.name
    if name in ("Godot_v4.7.2-stable_win64.exe", "Godot_v4.7.2-stable_win64_console.exe"):
        return verify_pinned_binary(godot_path, name)
    return verify_pinned_binary(godot_path, "Godot_v4.7.2-stable_win64.exe")


def run_bench_or_soak(args):
    out_dir, work_dir = _prepare_work_dir(args.out, args.win_work)
    pack_path = args.pack.resolve()
    godot_path = args.godot.resolve()
    pack_before = sha256_file(pack_path)
    godot_sha = _verify_godot_exe(godot_path, args.allow_unpinned_engine)

    # Copy script and pack locally into Windows work dir so 9P latency never skews timings.
    win_script = work_dir / "native_bench.gd"
    win_pack = work_dir / "CivicPulse.pck"
    csv_dir = work_dir / "csv"
    csv_dir.mkdir(exist_ok=True)
    shutil.copyfile(HERE / "native_bench.gd", win_script)
    shutil.copyfile(pack_path, win_pack)

    ps_script = work_dir / "run_native.ps1"
    ps_script.write_text(PS_RUNNER_SCRIPT, encoding="utf-8")

    warmup_ms = args.warmup_s * 1000
    observe_ms = args.observe_s * 1000
    smoke_frames = args.smoke_frames if args.smoke else 0
    if args.smoke and args.warmup_s == 60:
        warmup_ms = 3000

    log_path = work_dir / "engine.log"
    godot_args = [
        "--rendering-driver", "vulkan",
        "--gpu-index", str(args.gpu_index),
        "--log-file", to_win_path(log_path),
        "--main-pack", to_win_path(win_pack),
        "--script", to_win_path(win_script),
    ]
    if args.vsync == "disabled":
        godot_args.insert(4, "--disable-vsync")
    godot_args.extend([
        "--",
        "--operations",
        "--out", to_win_path(csv_dir),
        "--preset", args.preset,
        "--mode", args.mode,
        "--warmup-ms", str(warmup_ms),
        "--observe-ms", str(observe_ms),
        "--cycles", str(args.cycles),
        "--max-fps", str(args.max_fps),
        "--vsync", args.vsync,
        "--stretch", args.stretch,
        "--smoke-frames", str(smoke_frames),
        "--smoke-batch", str(args.smoke_batch),
    ])
    if args.preset == "1440p_high":
        godot_args.append("--high")

    args_json = work_dir / "args.json"
    args_json.write_text(json.dumps(godot_args), encoding="utf-8")
    proc_tel = work_dir / "proc_telemetry.csv"
    gpu_tel = work_dir / "gpu_telemetry.csv"
    host_info_path = work_dir / "host_info.json"

    sample_ms = 500 if args.smoke else args.sample_ms
    timeout_s = max(180, (warmup_ms + observe_ms) // 1000 + 900) if args.mode == "soak" else 1800
    res = run_ps(
        to_win_path(ps_script),
        [
            "-ExePath", to_win_path(godot_path),
            "-ArgsJsonPath", to_win_path(args_json),
            "-WorkDir", to_win_path(work_dir),
            "-ProcTelPath", to_win_path(proc_tel),
            "-GpuTelPath", to_win_path(gpu_tel),
            "-HostInfoPath", to_win_path(host_info_path),
            "-SampleMs", str(sample_ms),
        ],
        timeout=timeout_s,
    )

    if sha256_file(pack_path) != pack_before:
        raise ValueError("CivicPulse.pck changed during benchmark!")

    log_lines = log_path.read_text(encoding="utf-8", errors="replace").splitlines() if log_path.exists() else []
    if res.returncode != 0:
        shutil.copyfile(log_path, out_dir / "engine.log") if log_path.exists() else None
        raise RuntimeError(f"Windows Godot exited {res.returncode}:\n{res.stdout}\n" + "\n".join(log_lines[-40:]))

    meta = None
    warm_info = None
    run_records = []
    intervals = []
    for line in log_lines:
        if line.startswith("meta "):
            meta = json.loads(line[5:])
        elif line.startswith("warmup "):
            warm_info = json.loads(line[7:])
        elif line.startswith("interval "):
            intervals.append(json.loads(line[9:]))
        elif line.startswith("win "):
            run_records.append(json.loads(line[4:]))
    if meta is None or warm_info is None:
        raise RuntimeError("Missing meta or warmup line in engine.log")
    meta["warmup_ms"] = warm_info["warmup_ms"]
    meta["steady_origin_offset_ms"] = warm_info.get("steady_offset_ms", warm_info["warmup_ms"])
    meta["pack_sha256"] = pack_before
    meta["godot_exe_name"] = godot_path.name
    meta["godot_exe_sha256"] = godot_sha
    meta["stretch"] = args.stretch
    meta["vsync"] = args.vsync

    warmup_rows = nm.load_frame_csv(csv_dir / warm_info["csv"])
    frames_by_run = [nm.load_frame_csv(csv_dir / rec["csv"]) for rec in run_records]
    start_epoch_ms = _parse_runner_footer(res.stdout)
    raw_host_samples = merge_host_telemetry(proc_tel, gpu_tel, start_epoch_ms)
    host_samples = nm.align_host_telemetry_to_origin(raw_host_samples, meta.get("origin_unix_ms"))
    host_info = json.loads(host_info_path.read_text(encoding="utf-8-sig")) if host_info_path.exists() else {}
    golden_pins = json.loads((ROOT / "tests/extraction/editor-packs.json").read_text(encoding="utf-8"))

    summary = nm.summarize_native_run(
        meta=meta,
        warmup_rows=warmup_rows,
        run_records=run_records,
        frames_by_run=frames_by_run,
        host_samples=host_samples,
        golden_pins=golden_pins,
        log_lines=log_lines,
        allow_smoke=args.smoke,
        interval_rows=intervals if (args.mode == "soak" or intervals) else None,
        soak_mode=(args.mode == "soak"),
        target_gpu_substring=args.target_gpu,
    )
    summary["host_info"] = host_info

    # Copy artifacts to private output directory.
    (out_dir / "summary.json").write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")
    (out_dir / "slow_frames.json").write_text(
        json.dumps(summary["slow_frames"], indent=2) + "\n", encoding="utf-8"
    )
    with (out_dir / "host_telemetry.jsonl").open("w", encoding="utf-8") as hf:
        for s in host_samples:
            hf.write(json.dumps(s, separators=(",", ":")) + "\n")
    shutil.copyfile(log_path, out_dir / "engine.log")
    csv_out = out_dir / "csv"
    csv_out.mkdir(exist_ok=True)
    for f in csv_dir.glob("*.csv"):
        shutil.copyfile(f, csv_out / f.name)

    if args.smoke:
        smoke_checks = {k: v for k, v in summary["a15"]["checks"].items() if k != "qualifies_a15_not_smoke"}
        if not all(smoke_checks.values()):
            failed = [k for k, v in smoke_checks.items() if not v]
            raise SystemExit(f"FAIL native smoke checks: {failed}")
        print(
            f"PASS native smoke ({args.preset}) adapter={meta['adapter_name']} "
            f"fb={meta['fb_size']} wall_p95={summary['steady_state']['wall_ms']['p95']}ms "
            f"gpu_p95={summary['steady_state']['render_gpu_ms']['p95']}ms "
            f"cpu_p95={summary['steady_state']['render_cpu_ms']['p95']}ms "
            f"vram_peak={round(summary['steady_state']['vram_bytes']['peak']/nm.MIB,1)}MiB"
        )
        return

    if not summary["a15"]["passed"]:
        failed = [k for k, v in summary["a15"]["checks"].items() if not v]
        raise SystemExit(f"FAIL A15 gates ({args.preset}): {failed}")
    print(f"PASS native {args.mode} ({args.preset}) runs={len(run_records)} summary={out_dir / 'summary.json'}")


def run_stress(args):
    out_dir, work_dir = _prepare_work_dir(args.out, args.win_work)
    pack_path = args.pack.resolve()
    godot_path = args.godot.resolve()
    pack_before = sha256_file(pack_path)
    godot_sha = _verify_godot_exe(godot_path, args.allow_unpinned_engine)

    win_script = work_dir / "native_stress.gd"
    win_pack = work_dir / "CivicPulse.pck"
    shutil.copyfile(HERE / "native_stress.gd", win_script)
    shutil.copyfile(pack_path, win_pack)

    ps_script = work_dir / "run_stress.ps1"
    ps_script.write_text(PS_RUNNER_SCRIPT, encoding="utf-8")

    log_path = work_dir / "engine.log"
    godot_args = [
        "--rendering-driver", "vulkan",
        "--gpu-index", str(args.gpu_index),
        "--disable-vsync",
        "--log-file", to_win_path(log_path),
        "--main-pack", to_win_path(win_pack),
        "--script", to_win_path(win_script),
        "--",
        "--preset", args.preset,
    ]
    if args.smoke:
        godot_args.append("--smoke")

    args_json = work_dir / "args.json"
    args_json.write_text(json.dumps(godot_args), encoding="utf-8")
    proc_tel = work_dir / "proc_telemetry.csv"
    gpu_tel = work_dir / "gpu_telemetry.csv"
    host_info_path = work_dir / "host_info.json"

    res = run_ps(
        to_win_path(ps_script),
        [
            "-ExePath", to_win_path(godot_path),
            "-ArgsJsonPath", to_win_path(args_json),
            "-WorkDir", to_win_path(work_dir),
            "-ProcTelPath", to_win_path(proc_tel),
            "-GpuTelPath", to_win_path(gpu_tel),
            "-HostInfoPath", to_win_path(host_info_path),
            "-SampleMs", str(500 if args.smoke else args.sample_ms),
        ],
        timeout=900,
    )
    if sha256_file(pack_path) != pack_before:
        raise ValueError("CivicPulse.pck changed during stress benchmark!")

    log_lines = log_path.read_text(encoding="utf-8", errors="replace").splitlines() if log_path.exists() else []
    if res.returncode != 0:
        raise RuntimeError(f"Windows Godot stress exited {res.returncode}:\n{res.stdout}\n" + "\n".join(log_lines[-40:]))

    meta = None
    static_steps = []
    entity_steps = []
    for line in log_lines:
        if line.startswith("meta "):
            meta = json.loads(line[5:])
        elif line.startswith("static "):
            static_steps.append(json.loads(line[7:]))
        elif line.startswith("entities "):
            entity_steps.append(json.loads(line[9:]))
    if meta is None:
        raise RuntimeError("Missing meta line in native_stress output")
    meta["pack_sha256"] = pack_before
    meta["godot_exe_name"] = godot_path.name
    meta["godot_exe_sha256"] = godot_sha

    start_epoch_ms = _parse_runner_footer(res.stdout)
    raw_host_samples = merge_host_telemetry(proc_tel, gpu_tel, start_epoch_ms)
    host_samples = nm.align_host_telemetry_to_origin(raw_host_samples, meta.get("origin_unix_ms"))
    host_info = json.loads(host_info_path.read_text(encoding="utf-8-sig")) if host_info_path.exists() else {}

    report = nm.summarize_native_stress(meta, static_steps, entity_steps, host_samples, log_lines)
    report["host_info"] = host_info

    (out_dir / "summary.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    with (out_dir / "host_telemetry.jsonl").open("w", encoding="utf-8") as hf:
        for s in host_samples:
            hf.write(json.dumps(s, separators=(",", ":")) + "\n")
    shutil.copyfile(log_path, out_dir / "engine.log")
    if not report["clean"]:
        raise SystemExit(f"FAIL native stress: {report['engine_errors']} engine errors")
    print(
        f"PASS native stress ({args.preset}) adapter={meta['adapter_name']} "
        f"static_100k_p95={report['static_multimesh'][-1]['wall_ms']['p95']}ms "
        f"entities_1k_coord_p95={report['simulated_entities'][-1]['coord_ms']['p95']}ms "
        f"entities_1k_wall_p95={report['simulated_entities'][-1]['wall_ms']['p95']}ms"
    )


def run_release_startup(args):
    out_dir, work_dir = _prepare_work_dir(args.out, args.win_work)
    exe_path = args.exe.resolve()
    exe_sha = (
        sha256_file(exe_path)
        if args.allow_unpinned_engine
        else verify_pinned_binary(exe_path, "windows_release_x86_64.exe")
    )
    pck_path = exe_path.with_suffix(".pck")
    pck_sha = sha256_file(pck_path) if pck_path.exists() else ""

    ps_script = work_dir / "run_startup.ps1"
    ps_script.write_text(PS_STARTUP_SCRIPT, encoding="utf-8")
    runs_n = 1 if args.smoke else args.startup_runs
    resolution = "2560x1440" if args.preset == "1440p_high" else "1920x1080"
    extra = [
        "-ExePath", to_win_path(exe_path),
        "-WorkDir", to_win_path(work_dir),
        "-Runs", str(runs_n),
        "-GpuIndex", str(args.gpu_index),
        "-Resolution", resolution,
    ]
    if args.preset == "1440p_high":
        extra.append("-High")
    res = run_ps(to_win_path(ps_script), extra, timeout=300)
    if res.returncode != 0:
        raise RuntimeError(f"Release startup probe failed:\n{res.stdout}")

    raw_runs = json.loads((work_dir / "startup_runs.json").read_text(encoding="utf-8-sig"))
    if isinstance(raw_runs, dict):
        raw_runs = [raw_runs]
    parsed_runs = []
    recipes = set()
    for r in raw_runs:
        if r["exit_code"] != 0:
            raise ValueError(f"CivicPulse.exe exited {r['exit_code']} on run {r['run']}")
        log_local = work_dir / f"startup_{r['run']}" / "godot.log"
        lines = log_local.read_text(encoding="utf-8", errors="replace").splitlines()
        parsed = nm.parse_release_startup_log(lines, target_gpu_substring=args.target_gpu)
        recipes.add(parsed["recipe_digest"])
        parsed["ready_ms"] = r["ready_ms"]
        parsed["total_ms"] = r["total_ms"]
        parsed_runs.append(parsed)
        shutil.copyfile(log_local, out_dir / f"startup_{r['run']}.log")
    if len(recipes) != 1:
        raise ValueError(f"Recipe digest changed across release launches: {recipes}")
    ready_times = [r["ready_ms"] for r in parsed_runs]
    summary = {
        "mode": "release-startup",
        "preset": args.preset,
        "resolution": resolution,
        "exe_sha256": exe_sha,
        "pck_sha256": pck_sha,
        "runs": len(parsed_runs),
        "recipe_digest": next(iter(recipes)),
        "adapter_name": parsed_runs[0]["adapter_name"],
        "vulkan_api": parsed_runs[0]["vulkan_api"],
        "renderer": parsed_runs[0]["renderer"],
        "ready_ms": ready_times,
        "median_ready_ms": round(statistics.median(ready_times), 3),
        "min_ready_ms": min(ready_times),
        "max_ready_ms": max(ready_times),
        "details": parsed_runs,
    }
    (out_dir / "summary.json").write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")
    print(
        f"PASS native release-startup ({args.preset}) runs={runs_n} "
        f"adapter={summary['adapter_name']} median_ready_ms={summary['median_ready_ms']}"
    )


def build_parser():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--mode", choices=("bench", "soak", "stress", "release-startup"), required=True)
    p.add_argument("--preset", choices=("1440p_high", "1080p_performance"), default="1440p_high")
    p.add_argument("--pack", type=Path, help="Verified release CivicPulse.pck (for bench/soak/stress)")
    p.add_argument("--exe", type=Path, help="Verified release CivicPulse.exe (for release-startup)")
    p.add_argument("--godot", type=Path,
                   default=Path(os.environ["USS_WIN_GODOT"]) if os.environ.get("USS_WIN_GODOT") else None,
                   help="Pinned Windows Godot_v4.7.2-stable_win64.exe (or set USS_WIN_GODOT)")
    p.add_argument("--out", type=Path, required=True, help="New private output directory outside Git")
    p.add_argument("--win-work", type=Path, default=None, help="Optional Windows temp working directory")
    p.add_argument("--gpu-index", type=int, default=0)
    p.add_argument("--target-gpu", default="RTX 5060 Ti")
    p.add_argument("--warmup-s", type=int, default=60)
    p.add_argument("--observe-s", type=int, default=1800)
    p.add_argument("--cycles", type=int, default=1, help="Number of 3-route cycles in bench mode")
    p.add_argument("--max-fps", type=int, default=0, help="0 = uncapped, 60 = 60Hz paced")
    p.add_argument("--vsync", choices=("disabled", "enabled", "adaptive", "mailbox"), default="disabled")
    p.add_argument("--stretch", choices=("canvas_items", "viewport"), default="canvas_items",
                   help="canvas_items renders true native 2560x1440/1920x1080 3D+2D; viewport matches shipping 1080p scale")
    p.add_argument("--sample-ms", type=int, default=2000, help="External Windows/nvidia-smi sample interval")
    p.add_argument("--startup-runs", type=int, default=5)
    p.add_argument("--smoke", action="store_true", help="Short <15s functional dry-run (NOT A15 qualification)")
    p.add_argument("--smoke-frames", type=int, default=120)
    p.add_argument("--smoke-batch", type=int, default=256)
    p.add_argument("--allow-unpinned-engine", action="store_true")
    return p


def main():
    parser = build_parser()
    args = parser.parse_args()
    if args.mode in ("bench", "soak", "stress") and not args.pack:
        parser.error(f"--pack is required for --mode {args.mode}")
    if args.mode in ("bench", "soak", "stress") and not args.godot:
        parser.error(f"--godot (or USS_WIN_GODOT) is required for --mode {args.mode}")
    if args.mode == "release-startup" and not args.exe:
        parser.error("--exe is required for --mode release-startup")
    if args.mode in ("bench", "soak"):
        run_bench_or_soak(args)
    elif args.mode == "stress":
        run_stress(args)
    else:
        run_release_startup(args)


if __name__ == "__main__":
    main()
