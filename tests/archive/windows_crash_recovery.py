"""Real native Windows NTFS forced-termination and cross-OS A11-A13 profile integrity harness.

Exercises actual OS TerminateProcess (taskkill /F /PID <windows_pid>) against native
Windows Godot 4.7.2 console (and optionally CivicPulse.exe) across all six write
boundaries, restarts twice after every forced kill to compare exact integrity digests,
generations, receipts, awards, Arc Loom unlocks, settings, and verified tapes, and
verifies OS-level A11-A13 scenarios on both native Windows NTFS and Linux.
"""
import argparse
import base64
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time

REPO_ROOT = Path(__file__).resolve().parents[2]
DATE = "2026-12-13"
RUN_SEED = "20261212"

# GDScript driver executed inside the target Godot runtime (native Windows or Linux).
DRIVER_GDSCRIPT = r'''extends SceneTree
const Archive := preload("res://archive.gd")
const Awards := preload("res://awards.gd")
const Journal := preload("res://journal.gd")
const Playback := preload("res://playback.gd")
const Receipt := preload("res://receipt.gd")
const Route := preload("res://route.gd")
const DATE := "2026-12-13"
const STEP := {"moveX": 127, "moveZ": 0, "dodge": false, "interact": false, "targetCycle": false, "choiceId": null}

var _args := {}


func _initialize() -> void:
	var user_args := OS.get_cmdline_user_args()
	var i := 0
	while i < user_args.size():
		var key := user_args[i]
		if key.begins_with("--") and i + 1 < user_args.size() and not user_args[i + 1].begins_with("--"):
			_args[key.trim_prefix("--")] = user_args[i + 1]
			i += 2
		elif key.begins_with("--"):
			_args[key.trim_prefix("--")] = "1"
			i += 1
		else:
			i += 1
	print("READY_PID ", OS.get_process_id())
	call_deferred("_dispatch")


func _groot() -> String:
	return ProjectSettings.globalize_path(Archive.ROOT)


func _generations() -> Array[int]:
	var result: Array[int] = []
	var root_path := _groot()
	if DirAccess.dir_exists_absolute(root_path):
		for name in DirAccess.get_directories_at(root_path):
			var suffix := name.trim_prefix("generation-")
			if name.begins_with("generation-") and suffix.is_valid_int() and str(int(suffix)) == suffix and int(suffix) > 0:
				result.append(int(suffix))
	result.sort()
	return result


func _stages() -> Array[String]:
	var result: Array[String] = []
	var root_path := _groot()
	if DirAccess.dir_exists_absolute(root_path):
		for name in DirAccess.get_directories_at(root_path):
			if name.begins_with("stage-"):
				result.append(name)
	result.sort()
	return result


func _run_extraction(route: Route) -> bool:
	var drive := preload("res://departure.gd").new()
	while not route.complete() and route.clock() < 13000:
		if not drive.advance(route, "phoenixSteps"):
			return false
	return route.state.terminal == "extracted"


func _wait_journal(journal: Journal) -> Variant:
	var out: Variant = null
	while journal.busy():
		out = journal.poll()
		await process_frame
	return out


func _inspect_profile(verify_tapes: bool) -> Dictionary:
	var store := Archive.new()
	var data := store.load()
	var gens := _generations()
	var stages := _stages()
	var digest := ""
	var receipts_valid := true
	var receipt_count := 0
	var tape_checks := {}
	var has_loom := false
	var award_labels: Array = []
	var settings_copy := {}
	if not data.is_empty():
		digest = JSON.stringify(data).sha256_text()
		receipt_count = data.receipts.size()
		for r in data.receipts:
			if r is Dictionary and r.has("schema"):
				if Receipt.share(r).is_empty():
					receipts_valid = false
		has_loom = Awards.has_loom(data.unlocks)
		award_labels = Awards.labels(data.unlocks)
		settings_copy = data.preferences.get("settings", {})
		if verify_tapes:
			for k in data.best_tapes:
				var entry: Dictionary = data.best_tapes[k]
				var verified := Playback.verify(entry.get("receipt", {}), entry.get("tape", ""))
				tape_checks[k] = {
					"ok": not verified.is_empty(),
					"ticks": entry.get("ticks", -1),
					"positions": verified.get("positions", PackedVector3Array()).size(),
					"court": verified.get("court", -1),
				}
	return {
		"status": store.status,
		"current": store.current(),
		"empty": data.is_empty(),
		"digest": digest,
		"generations": gens,
		"last_generation": gens.back() if not gens.is_empty() else 0,
		"stages": stages,
		"receipt_count": receipt_count,
		"receipts_valid": receipts_valid,
		"best_tape_count": data.get("best_tapes", {}).size() if not data.is_empty() else 0,
		"tape_checks": tape_checks,
		"has_loom": has_loom,
		"award_labels": award_labels,
		"settings": settings_copy,
	}


func _emit(tag: String, payload: Dictionary) -> void:
	print(tag, " ", JSON.stringify(payload))


func _dispatch() -> void:
	var mode: String = _args.get("mode", "")
	match mode:
		"inspect":
			var verify_tapes: bool = str(_args.get("verify-tapes", "0")) == "1"
			_emit("INSPECT", _inspect_profile(verify_tapes))
			quit(0)
		"seed_base":
			quit(0 if _do_seed_base() else 1)
		"seed_two_gens":
			quit(0 if _do_seed_two_gens() else 1)
		"repair_commit":
			quit(0 if _do_repair_commit() else 1)
		"readonly_check":
			quit(0 if _do_readonly_check() else 1)
		"build_win_fixture":
			quit(0 if await _do_build_win_fixture() else 1)
		"kill_mid_stage":
			await _do_kill_mid_stage()
		"kill_settings_loop":
			await _do_kill_settings_loop()
		"kill_receipt_loop":
			await _do_kill_receipt_loop()
		"kill_promotion_loop":
			await _do_kill_promotion_loop()
		"kill_rapid_commits":
			await _do_kill_rapid_commits()
		"kill_bg_verify_win":
			await _do_kill_bg_verify_win()
		"kill_bg_verify_load":
			await _do_kill_bg_verify_load()
		"complete_win_clean":
			quit(0 if await _do_complete_win_clean() else 1)
		_:
			push_error("Unknown driver mode: " + mode)
			quit(2)


func _do_seed_base() -> bool:
	var journal := Journal.new()
	if not journal.save_preference("settings", {
		"enlarged": false, "reduced": false, "captions": true, "quality": "performance",
		"mix": [100, 100, 100], "contrast": false, "rumble": false, "ghost": true
	}):
		return false
	var route := Route.new()
	if not route.operation("standard", "20261212", "civicPulse", "assist"):
		return false
	journal.begin(route, DATE, false)
	if not route.move(STEP):
		return false
	journal.leave(route)
	_emit("SEEDED", _inspect_profile(false))
	return true


func _do_seed_two_gens() -> bool:
	var store := Archive.new()
	var data := store.load()
	if data.is_empty():
		return false
	data.preferences["settings"] = {"enlarged": false, "mix": [100, 100, 100], "step": 1}
	if not store.commit(data):
		return false
	data.preferences["settings"] = {"enlarged": true, "mix": [75, 100, 100], "step": 2}
	if not store.commit(data):
		return false
	_emit("SEEDED", _inspect_profile(false))
	return true


func _do_repair_commit() -> bool:
	var store := Archive.new()
	var data := store.load()
	if data.is_empty():
		_emit("REPAIR", {"ok": false, "load_status": store.status})
		return false
	var load_status := store.status
	data.preferences["repaired"] = int(_args.get("marker", "1"))
	var ok := store.commit(data)
	_emit("REPAIR", {"ok": ok, "load_status": load_status, "commit_status": store.status, "inspect": _inspect_profile(false)})
	return ok


func _do_readonly_check() -> bool:
	var store := Archive.new()
	var data := store.load()
	var load_status := store.status
	var before_digest := JSON.stringify(data).sha256_text() if not data.is_empty() else ""
	var mutated := data.duplicate(true)
	if not mutated.is_empty():
		mutated.preferences["readonly_attempt"] = 99
	var committed := store.commit(mutated) if not mutated.is_empty() else false
	_emit("READONLY", {
		"load_status": load_status,
		"committed": committed,
		"commit_status": store.status,
		"before_digest": before_digest,
		"after_digest": JSON.stringify(Archive.new().load()).sha256_text(),
	})
	return load_status == "loaded" and not committed and store.status == "io_error"


func _do_build_win_fixture() -> bool:
	var out_path: String = _args.get("out", "")
	if out_path.is_empty():
		return false
	var route := Route.new()
	if not route.operation("standard", "20261212", "chorus", "assist"):
		return false
	var journal := Journal.new()
	journal.begin(route, DATE, true)
	if not _run_extraction(route):
		return false
	await _wait_journal(journal)
	var data := Archive.new().load()
	if not Awards.has_loom(data.unlocks) or data.best_tapes.size() != 1:
		return false
	var file := FileAccess.open(out_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	file.flush()
	file.close()
	_emit("FIXTURE_BUILT", _inspect_profile(true))
	return true


func _do_kill_mid_stage() -> void:
	# Hold an open write handle on a partially written stage directory before rename_absolute.
	var root_path := _groot()
	var stage := root_path + "/stage-" + str(OS.get_process_id(), "-", Time.get_ticks_usec(), "-1")
	DirAccess.make_dir_recursive_absolute(stage)
	var file := FileAccess.open(stage + Archive.FILE, FileAccess.WRITE)
	file.store_string(Archive.VERSION + ":99\n" + "a".repeat(64) + "\n{\"preferences\":{\"partial\":")
	file.flush()
	print("BOUNDARY_ACTIVE mid_stage ", stage)
	# Busy wait until external TerminateProcess kills this process while file handle stays open.
	var deadline := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline:
		await process_frame
	file.close()
	quit(9)


func _do_kill_settings_loop() -> void:
	var journal := Journal.new()
	var count := 0
	var deadline := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline:
		count += 1
		var ok := journal.save_preference("settings", {
			"enlarged": (count % 2) == 0, "reduced": false, "captions": true,
			"quality": "high" if (count % 3) == 0 else "performance",
			"mix": [25 + (count % 4) * 25, 100, 100], "contrast": (count % 5) == 0,
			"rumble": false, "ghost": true, "seq": count
		})
		if not ok:
			push_error("save_preference failed at iteration " + str(count))
			quit(3)
			return
		if count == 2:
			print("BOUNDARY_ACTIVE settings_save ", count)
	quit(9)


func _do_kill_receipt_loop() -> void:
	var journal := Journal.new()
	var count := 0
	var deadline := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline:
		count += 1
		var route := Route.new()
		if not route.operation("standard", "20261212", "civicPulse", "assist"):
			quit(3)
			return
		journal.begin(route, DATE, false)
		if not route.move(STEP):
			quit(3)
			return
		journal.leave(route)
		if count == 2:
			print("BOUNDARY_ACTIVE receipt_commit ", count)
	quit(9)


func _do_kill_promotion_loop() -> void:
	var fixture_path: String = _args.get("fixture", "")
	var raw := FileAccess.get_file_as_string(fixture_path)
	var fixture: Dictionary = JSON.parse_string(raw)
	# Restore ints from parsed JSON fixture.
	var store := Archive.new()
	var base := store.load()
	if base.is_empty():
		quit(3)
		return
	var tape_key: String = fixture.best_tapes.keys()[0]
	# Coerce parsed floats back to ints on the fixture.
	var restored: Dictionary = _coerce_ints(fixture)
	var entry_clean: Dictionary = restored.best_tapes[tape_key]
	var win_receipt: Dictionary = entry_clean.receipt
	var win_unlocks: Dictionary = Awards.after_verified({}, win_receipt, true)
	# Seed the extracted receipt first (pre-promotion committed state).
	base.receipts.append(win_receipt)
	if not store.commit(base):
		quit(3)
		return
	# Continuously promote full verified best tape + Arc Loom unlocks (atomically paired).
	var count := 0
	var deadline := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline:
		count += 1
		var next := base.duplicate(true)
		next.preferences["promo_iter"] = count
		next.unlocks = win_unlocks.duplicate(true)
		next.best_tapes[tape_key] = entry_clean.duplicate(true)
		if not store.commit(next):
			quit(3)
			return
		base = next
		if count == 2:
			print("BOUNDARY_ACTIVE promotion_commit ", count)
	quit(9)


func _do_kill_rapid_commits() -> void:
	var fixture_path: String = _args.get("fixture", "")
	var store := Archive.new()
	var data := store.load()
	if data.is_empty():
		quit(3)
		return
	if data.best_tapes.is_empty() and not fixture_path.is_empty():
		var fixture: Dictionary = _coerce_ints(JSON.parse_string(FileAccess.get_file_as_string(fixture_path)))
		data.best_tapes = fixture.best_tapes
		data.unlocks = fixture.unlocks
		while data.receipts.size() < 50:
			data.receipts.append(fixture.receipts[0].duplicate(true))
	var count := 0
	var deadline := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline:
		count += 1
		data.preferences["rapid_seq"] = count
		if not store.commit(data):
			quit(3)
			return
		if count == 5:
			print("BOUNDARY_ACTIVE rapid_commits ", count)
	quit(9)


func _do_kill_bg_verify_win() -> void:
	var route := Route.new()
	if not route.operation("standard", "20261212", "chorus", "assist"):
		quit(3)
		return
	var journal := Journal.new()
	journal.begin(route, DATE, true)
	if not _run_extraction(route):
		quit(3)
		return
	if not journal.busy():
		push_error("Expected background win verification to be busy")
		quit(3)
		return
	print("BOUNDARY_ACTIVE bg_verify_win")
	# Do NOT poll — wait to be hard-killed while background worker thread is verifying!
	var deadline := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline:
		await process_frame
	journal.leave(route)
	quit(9)


func _do_kill_bg_verify_load() -> void:
	var route := Route.new()
	if not route.operation("standard", "20261212", "chorus", "assist"):
		quit(3)
		return
	var journal := Journal.new()
	journal.begin(route, DATE, true)
	if not journal.busy():
		push_error("Expected background load verification to be busy")
		quit(3)
		return
	print("BOUNDARY_ACTIVE bg_verify_load")
	var deadline := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline:
		await process_frame
	journal.leave(route)
	quit(9)


func _do_complete_win_clean() -> bool:
	var route := Route.new()
	if not route.operation("standard", "20261212", "chorus", "assist"):
		return false
	var journal := Journal.new()
	journal.begin(route, DATE, true)
	await _wait_journal(journal)
	if not _run_extraction(route):
		return false
	await _wait_journal(journal)
	var info := _inspect_profile(true)
	_emit("CLEAN_WIN", info)
	journal.leave(route)
	return info.has_loom and info.best_tape_count == 1


func _coerce_ints(value: Variant) -> Variant:
	if value is float:
		return int(value)
	if value is Array:
		var out := []
		for item in value:
			out.append(_coerce_ints(item))
		return out
	if value is Dictionary:
		var out := {}
		for key in value:
			out[key] = _coerce_ints(value[key])
		return out
	return value
'''


def to_win_path(path: Path) -> str:
    """Convert a WSL /mnt/<drive>/... path to Windows <DRIVE>:\\... without following links."""
    s = os.path.abspath(str(path))
    if s.startswith("/mnt/") and len(s) >= 7 and s[6] == "/":
        drive = s[5].upper()
        rest = s[7:].replace("/", "\\")
        return f"{drive}:\\{rest}"
    return s


def win_env(appdata_win: str) -> dict:
    env = dict(os.environ)
    env["APPDATA"] = appdata_win
    env["LOCALAPPDATA"] = appdata_win
    env["USERPROFILE"] = appdata_win
    env["WSLENV"] = "APPDATA:LOCALAPPDATA:USERPROFILE"
    return env


def linux_env(home_path: Path) -> dict:
    s = str(home_path)
    return dict(os.environ, HOME=s, XDG_DATA_HOME=s, XDG_CONFIG_HOME=s, XDG_CACHE_HOME=s)


def run_ps(script: str, env_vars: dict | None = None, base_env: dict | None = None,
           check: bool = False, timeout: int = 30) -> subprocess.CompletedProcess:
    """Execute PowerShell with UTF-16LE -EncodedCommand and env-var parameter passing."""
    env = dict(base_env if base_env is not None else os.environ)
    wsl_keys = [k for k in env.get("WSLENV", "").split(":") if k]
    if env_vars:
        for key, value in env_vars.items():
            env[key] = value
            if key not in wsl_keys:
                wsl_keys.append(key)
    if wsl_keys:
        env["WSLENV"] = ":".join(wsl_keys)
    encoded = base64.b64encode(script.encode("utf-16-le")).decode("ascii")
    return subprocess.run(
        ["powershell.exe", "-NoProfile", "-EncodedCommand", encoded],
        env=env, stdin=subprocess.DEVNULL, capture_output=True, text=True, check=check, timeout=timeout,
    )


def get_win_username() -> str:
    return run_ps("$env:USERNAME", check=True).stdout.strip()


def force_clean_win_dir(path: Path, win_user: str) -> None:
    if not path.exists() and not path.is_symlink():
        return
    wpath = to_win_path(path)
    subprocess.run(["icacls.exe", wpath, "/reset", "/T", "/L", "/Q"],
                   stdin=subprocess.DEVNULL, capture_output=True, timeout=30)
    subprocess.run(["icacls.exe", wpath, "/remove:d", win_user, "/T", "/L", "/Q"],
                   stdin=subprocess.DEVNULL, capture_output=True, timeout=30)
    run_ps(
        '$p = $env:USS_PATH; '
        'if (Test-Path -LiteralPath $p) { '
        '  $item = Get-Item -LiteralPath $p -Force; '
        '  if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { [IO.Directory]::Delete($p, $false) } '
        '  else { '
        '    Get-ChildItem -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue '
        '      | Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint } '
        '      | ForEach-Object { [IO.Directory]::Delete($_.FullName, $false) }; '
        '    Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue '
        '  } '
        '}',
        env_vars={"USS_PATH": wpath},
    )
    if path.exists():
        shutil.rmtree(path, ignore_errors=True)


def run_driver(godot: str, game_arg: str, script_arg: str, env: dict, mode: str,
               extra_args=(), cwd=None, timeout=180) -> tuple[int, str, dict]:
    cmd = [godot, "--headless", "--path", game_arg, "--script", script_arg, "--", "--mode", mode, *extra_args]
    res = subprocess.run(
        cmd, env=env, cwd=cwd, stdin=subprocess.DEVNULL,
        capture_output=True, text=True, timeout=timeout,
    )
    combined = res.stdout + "\n" + res.stderr
    parsed = {}
    for line in res.stdout.splitlines():
        for tag in ("INSPECT ", "SEEDED ", "REPAIR ", "READONLY ", "FIXTURE_BUILT ", "CLEAN_WIN "):
            if line.startswith(tag):
                parsed[tag.strip()] = json.loads(line[len(tag):])
    return res.returncode, combined, parsed


def assert_no_engine_errors(log: str, context: str) -> None:
    for line in log.splitlines():
        if "SCRIPT ERROR:" in line or "ERROR:" in line:
            raise AssertionError(f"Unexpected Godot error during {context}:\n{log}")


def spawn_and_terminate_windows(godot_win: str, game_win: str, script_win: str,
                                appdata_win: str, mode: str, kill_delay_ms: int = 0,
                                extra_args=(), cwd=None) -> dict:
    """Launch native Windows Godot, wait for BOUNDARY_ACTIVE, then invoke real taskkill /F /PID."""
    cmd = [godot_win, "--headless", "--path", game_win, "--script", script_win,
           "--", "--mode", mode, *extra_args]
    proc = subprocess.Popen(
        cmd, env=win_env(appdata_win), cwd=cwd,
        stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
        text=True, bufsize=1,
    )
    win_pid = None
    boundary_line = ""
    stdout_lines = []
    start = time.monotonic()
    try:
        assert proc.stdout is not None
        while time.monotonic() - start < 150:
            line = proc.stdout.readline()
            if not line:
                break
            line = line.rstrip("\r\n")
            stdout_lines.append(line)
            if line.startswith("READY_PID "):
                win_pid = int(line.split()[1])
            elif line.startswith("BOUNDARY_ACTIVE "):
                boundary_line = line
                break
        if not win_pid or not boundary_line:
            stderr_rest = proc.stderr.read() if proc.stderr else ""
            proc.kill()
            proc.wait(timeout=10)
            raise AssertionError(
                f"Did not reach BOUNDARY_ACTIVE for {mode}: win_pid={win_pid} stdout={stdout_lines} stderr={stderr_rest}"
            )
        if kill_delay_ms > 0:
            time.sleep(kill_delay_ms / 1000.0)
        early_rc = proc.poll()
        if early_rc is not None:
            stderr_rest = proc.stderr.read() if proc.stderr else ""
            raise AssertionError(
                f"Target exited before forced termination for {mode} (rc={early_rc}): {stderr_rest}"
            )
        # Real OS Win32 TerminateProcess via taskkill /F /PID!
        tk = subprocess.run(
            ["taskkill.exe", "/F", "/PID", str(win_pid)],
            stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=15,
        )
        tk_out = (tk.stdout + tk.stderr).strip()
        try:
            exit_code = proc.wait(timeout=15)
        except subprocess.TimeoutExpired:
            proc.kill()
            exit_code = proc.wait(timeout=10)
            raise AssertionError(f"Process {win_pid} did not exit after taskkill /F ({mode}): {tk_out}")
        stderr_tail = proc.stderr.read() if proc.stderr else ""
        if tk.returncode != 0:
            raise AssertionError(
                f"taskkill /F /PID {win_pid} failed for {mode} (rc={tk.returncode}, proc_rc={exit_code}): "
                f"{tk_out}\nstderr={stderr_tail}"
            )
        if exit_code in (0, 3, 9):
            raise AssertionError(
                f"Unexpected non-forced exit code {exit_code} for {mode} (pid={win_pid}): "
                f"{tk_out}\nstderr={stderr_tail}"
            )
        return {
            "mode": mode,
            "win_pid": win_pid,
            "boundary": boundary_line,
            "kill_delay_ms": kill_delay_ms,
            "taskkill_rc": tk.returncode,
            "taskkill_out": tk_out,
            "proc_exit_code": exit_code,
            "stderr_tail": stderr_tail.strip(),
        }
    except Exception:
        if proc.poll() is None:
            proc.kill()
            proc.wait(timeout=10)
        raise


def restart_twice_and_compare(godot: str, game_arg: str, script_arg: str, env: dict,
                              verify_tapes: bool, context: str) -> dict:
    """Cold-start twice in independent OS processes and assert identical profile integrity."""
    r1_rc, r1_log, r1_data = run_driver(
        godot, game_arg, script_arg, env, "inspect",
        extra_args=("--verify-tapes", "1" if verify_tapes else "0"),
    )
    assert r1_rc == 0, f"Restart 1 failed for {context}:\n{r1_log}"
    assert_no_engine_errors(r1_log, f"{context} restart-1")

    r2_rc, r2_log, r2_data = run_driver(
        godot, game_arg, script_arg, env, "inspect",
        extra_args=("--verify-tapes", "1" if verify_tapes else "0"),
    )
    assert r2_rc == 0, f"Restart 2 failed for {context}:\n{r2_log}"
    assert_no_engine_errors(r2_log, f"{context} restart-2")

    i1 = r1_data["INSPECT"]
    i2 = r2_data["INSPECT"]
    if i1 != i2:
        raise AssertionError(f"Restart-1 vs Restart-2 mismatch in {context}:\nR1={i1}\nR2={i2}")
    if i1["empty"] or i1["status"] not in ("loaded", "recovered") or not i1["current"]:
        raise AssertionError(f"Invalid recovered profile in {context}: {i1}")
    if not i1["receipts_valid"]:
        raise AssertionError(f"Corrupt receipt found after recovery in {context}: {i1}")
    if verify_tapes:
        for key, tc in i1["tape_checks"].items():
            if not tc["ok"] or tc["positions"] != 12165 or tc["court"] < 1:
                raise AssertionError(f"Stored best tape failed Playback.verify in {context}: {key}={tc}")
    return i1


def run_windows_crash_suite(godot_win: str, win_game: Path, win_scratch: Path, win_user: str) -> dict:
    game_win = to_win_path(win_game)
    script_path = win_scratch / "crash_driver.gd"
    script_path.write_text(DRIVER_GDSCRIPT, encoding="utf-8")
    script_win = to_win_path(script_path)
    results = {}

    # Build a reusable real verified Standard extraction fixture once on native Windows.
    fixture_home = win_scratch / "w_fixture_home"
    force_clean_win_dir(fixture_home, win_user)
    fixture_home.mkdir(parents=True)
    fixture_json = win_scratch / "win_fixture.json"
    rc, log, data = run_driver(
        godot_win, game_win, script_win, win_env(to_win_path(fixture_home)),
        "build_win_fixture", extra_args=("--out", to_win_path(fixture_json)),
    )
    assert rc == 0 and "FIXTURE_BUILT" in data, f"Fixture build failed:\n{log}"
    assert_no_engine_errors(log, "build_win_fixture")
    results["fixture"] = data["FIXTURE_BUILT"]
    print("PASS win fixture built (Arc Loom + verified 12164-tick tape)")

    # --- Boundary 1: Mid-staging write (before rename_absolute) ---
    b1_home = win_scratch / "w_b1_mid_stage"
    force_clean_win_dir(b1_home, win_user)
    b1_home.mkdir(parents=True)
    b1_env = win_env(to_win_path(b1_home))
    rc, log, seeded = run_driver(godot_win, game_win, script_win, b1_env, "seed_base")
    assert rc == 0, log
    base_info = seeded["SEEDED"]
    kill1 = spawn_and_terminate_windows(godot_win, game_win, script_win, to_win_path(b1_home), "kill_mid_stage")
    after1 = restart_twice_and_compare(godot_win, game_win, script_win, b1_env, False, "b1_mid_stage")
    assert after1["digest"] == base_info["digest"], f"Mid-stage crash altered digest: {after1} vs {base_info}"
    assert after1["last_generation"] == base_info["last_generation"]
    assert len(after1["stages"]) == 1, f"Expected orphan stage dir on disk after kill: {after1['stages']}"
    # Verify fresh orphan is preserved on immediate commit, then stale (>60s) orphan IS cleaned on next commit!
    rc, log, rep_fresh = run_driver(godot_win, game_win, script_win, b1_env, "repair_commit", ("--marker", "10"))
    assert rc == 0 and rep_fresh["REPAIR"]["ok"], log
    assert len(rep_fresh["REPAIR"]["inspect"]["stages"]) == 1, "Fresh cross-process stage dir should not be deleted prematurely"
    orphan_dir = b1_home / "ultimate-encounter-test" / "ultimate-v3" / after1["stages"][0]
    old_ts = time.time() - 180
    os.utime(orphan_dir / "profile", (old_ts, old_ts))
    os.utime(orphan_dir, (old_ts, old_ts))
    rc, log, rep_stale = run_driver(godot_win, game_win, script_win, b1_env, "repair_commit", ("--marker", "11"))
    assert rc == 0 and rep_stale["REPAIR"]["ok"], log
    assert rep_stale["REPAIR"]["inspect"]["stages"] == [], f"Stale orphan stage dir not cleaned: {rep_stale}"
    results["boundary_1_mid_stage"] = {"kill": kill1, "recovered": after1, "stale_cleaned": True}
    print("PASS boundary 1: mid-staging TerminateProcess + 2x restart + stale orphan cleanup")

    # --- Boundary 2: During settings preference save (3 staggered timings) ---
    b2_trials = []
    for delay_ms in (10, 35, 75):
        b2_home = win_scratch / f"w_b2_settings_{delay_ms}"
        force_clean_win_dir(b2_home, win_user)
        b2_home.mkdir(parents=True)
        b2_env = win_env(to_win_path(b2_home))
        rc, log, _ = run_driver(godot_win, game_win, script_win, b2_env, "seed_base")
        assert rc == 0, log
        kill2 = spawn_and_terminate_windows(
            godot_win, game_win, script_win, to_win_path(b2_home), "kill_settings_loop", kill_delay_ms=delay_ms
        )
        after2 = restart_twice_and_compare(godot_win, game_win, script_win, b2_env, False, f"b2_settings_{delay_ms}")
        assert after2["last_generation"] >= 3, f"Expected committed settings generations before kill: {after2}"
        assert after2["settings"].get("seq", 0) >= 2, f"Expected valid settings sequence: {after2}"
        b2_trials.append({"delay_ms": delay_ms, "kill": kill2, "recovered": after2})
    results["boundary_2_settings_save"] = b2_trials
    print("PASS boundary 2: settings save TerminateProcess (3 timings) + 2x restart")

    # --- Boundary 3: During receipt commit after run finish ---
    b3_home = win_scratch / "w_b3_receipt_commit"
    force_clean_win_dir(b3_home, win_user)
    b3_home.mkdir(parents=True)
    b3_env = win_env(to_win_path(b3_home))
    rc, log, _ = run_driver(godot_win, game_win, script_win, b3_env, "seed_base")
    assert rc == 0, log
    kill3 = spawn_and_terminate_windows(
        godot_win, game_win, script_win, to_win_path(b3_home), "kill_receipt_loop", kill_delay_ms=25
    )
    after3 = restart_twice_and_compare(godot_win, game_win, script_win, b3_env, False, "b3_receipt_commit")
    assert 3 <= after3["receipt_count"] <= 50 and after3["receipts_valid"], f"Receipt commit recovery invalid: {after3}"
    results["boundary_3_receipt_commit"] = {"kill": kill3, "recovered": after3}
    print(f"PASS boundary 3: receipt commit TerminateProcess (receipts={after3['receipt_count']}, gen={after3['last_generation']}) + 2x restart")

    # --- Boundary 4: During best-tape & Arc Loom unlock promotion commit ---
    b4_home = win_scratch / "w_b4_promotion"
    force_clean_win_dir(b4_home, win_user)
    b4_home.mkdir(parents=True)
    b4_env = win_env(to_win_path(b4_home))
    rc, log, _ = run_driver(godot_win, game_win, script_win, b4_env, "seed_base")
    assert rc == 0, log
    kill4 = spawn_and_terminate_windows(
        godot_win, game_win, script_win, to_win_path(b4_home), "kill_promotion_loop",
        kill_delay_ms=25, extra_args=("--fixture", to_win_path(fixture_json)),
    )
    after4 = restart_twice_and_compare(godot_win, game_win, script_win, b4_env, True, "b4_promotion")
    # Atomicity: Arc Loom unlock and verified best tape must match atomically.
    assert after4["has_loom"] == (after4["best_tape_count"] == 1), f"Torn promotion state: {after4}"
    assert after4["has_loom"], f"Expected at least one committed promotion generation: {after4}"
    assert after4["award_labels"] == ["Arc Loom", "City Key", "Full Service"], f"Unexpected awards: {after4}"
    results["boundary_4_promotion_commit"] = {"kill": kill4, "recovered": after4}
    print(f"PASS boundary 4: best-tape & Arc Loom promotion TerminateProcess (gen={after4['last_generation']}) + 2x restart + Playback.verify")

    # --- Boundary 5: During rapid back-to-back generation commits & pruning (3 consecutive kills!) ---
    b5_home = win_scratch / "w_b5_rapid_commits"
    force_clean_win_dir(b5_home, win_user)
    b5_home.mkdir(parents=True)
    b5_env = win_env(to_win_path(b5_home))
    rc, log, _ = run_driver(godot_win, game_win, script_win, b5_env, "seed_base")
    assert rc == 0, log
    b5_rounds = []
    prev_gen = 0
    for rnd in range(1, 4):
        kill5 = spawn_and_terminate_windows(
            godot_win, game_win, script_win, to_win_path(b5_home), "kill_rapid_commits",
            kill_delay_ms=20 * rnd, extra_args=("--fixture", to_win_path(fixture_json)),
        )
        after5 = restart_twice_and_compare(godot_win, game_win, script_win, b5_env, True, f"b5_rapid_round_{rnd}")
        assert after5["last_generation"] > prev_gen, f"Generation did not progress: {after5['last_generation']} <= {prev_gen}"
        assert after5["has_loom"] and after5["best_tape_count"] == 1 and after5["receipt_count"] == 50
        prev_gen = after5["last_generation"]
        b5_rounds.append({"round": rnd, "kill": kill5, "recovered": after5})
    results["boundary_5_rapid_commits"] = b5_rounds
    print(f"PASS boundary 5: 3x rapid commit+prune TerminateProcess (final gen={prev_gen}) + 2x restart + Playback.verify")

    # --- Boundary 6: During background replay verification (interrupted win verify + load verify + clean retry) ---
    b6_home = win_scratch / "w_b6_bg_verify"
    force_clean_win_dir(b6_home, win_user)
    b6_home.mkdir(parents=True)
    b6_env = win_env(to_win_path(b6_home))
    rc, log, _ = run_driver(godot_win, game_win, script_win, b6_env, "seed_base")
    assert rc == 0, log
    kill6_win = spawn_and_terminate_windows(
        godot_win, game_win, script_win, to_win_path(b6_home), "kill_bg_verify_win", kill_delay_ms=10
    )
    after6_win = restart_twice_and_compare(godot_win, game_win, script_win, b6_env, True, "b6_bg_verify_win")
    # Receipt WAS committed before background verification started, but unverified best & Arc Loom MUST NOT be published!
    assert after6_win["receipt_count"] == 2, f"Expected extracted receipt persisted before bg verify: {after6_win}"
    assert not after6_win["has_loom"] and after6_win["best_tape_count"] == 0, f"Unverified best/unlock leaked on kill: {after6_win}"
    # Retry cleanly -> completes verification -> promotes best tape & Arc Loom -> restart twice!
    rc, log, clean_win = run_driver(godot_win, game_win, script_win, b6_env, "complete_win_clean")
    assert rc == 0 and "CLEAN_WIN" in clean_win, f"Clean retry after interrupted verify failed:\n{log}"
    assert_no_engine_errors(log, "b6_clean_retry")
    after6_clean = restart_twice_and_compare(godot_win, game_win, script_win, b6_env, True, "b6_after_clean_retry")
    assert after6_clean["has_loom"] and after6_clean["best_tape_count"] == 1
    # Now also kill mid background LOAD verification (loading existing best ghost)!
    kill6_load = spawn_and_terminate_windows(
        godot_win, game_win, script_win, to_win_path(b6_home), "kill_bg_verify_load", kill_delay_ms=10
    )
    after6_load = restart_twice_and_compare(godot_win, game_win, script_win, b6_env, True, "b6_bg_verify_load")
    assert after6_load["digest"] == after6_clean["digest"], "Interrupted load verification mutated persisted profile"
    results["boundary_6_bg_verify"] = {
        "kill_win": kill6_win, "after_win_kill": after6_win,
        "after_clean_retry": after6_clean, "kill_load": kill6_load, "after_load_kill": after6_load,
    }
    print("PASS boundary 6: background win & load verification TerminateProcess + clean retry + 2x restart")
    return results


def run_os_matrix(platform_label: str, godot: str, game_dir: Path, scratch: Path,
                  win_user: str = "") -> dict:
    is_win = platform_label == "windows"
    game_arg = to_win_path(game_dir) if is_win else str(game_dir)
    script_path = scratch / f"matrix_driver_{platform_label}.gd"
    script_path.write_text(DRIVER_GDSCRIPT, encoding="utf-8")
    script_arg = to_win_path(script_path) if is_win else str(script_path)
    out = {}

    def make_env(home_path: Path) -> dict:
        return win_env(to_win_path(home_path)) if is_win else linux_env(home_path)

    def clean_dir(path: Path) -> None:
        if is_win:
            force_clean_win_dir(path, win_user)
        elif path.is_symlink():
            path.unlink()
        elif path.exists():
            for root_p, dirs, _ in os.walk(path):
                os.chmod(root_p, 0o700)
                for d in dirs:
                    dp = Path(root_p) / d
                    if not dp.is_symlink():
                        os.chmod(dp, 0o700)
            shutil.rmtree(path)

    # 1. Corrupt primary + valid backup recovery -> repair commit -> restart twice;
    #    Corrupt backup + valid primary; Both corrupt -> fail closed; Old profile preservation.
    c_home = scratch / f"m1_corrupt_{platform_label}"
    clean_dir(c_home)
    c_home.mkdir(parents=True)
    # Seed legacy sibling city-1 / city-2 dirs alongside ultimate-v3.
    user_dir = c_home / "ultimate-encounter-test"
    for legacy in ("city-1", "city-2"):
        (user_dir / legacy).mkdir(parents=True)
        (user_dir / legacy / "save.json").write_text(f'{{"legacy":"{legacy}"}}', encoding="utf-8")
    c_env = make_env(c_home)
    rc, log, seeded = run_driver(godot, game_arg, script_arg, c_env, "seed_two_gens")
    assert rc == 0, log
    root_dir = user_dir / "ultimate-v3"
    gen1_file = root_dir / "generation-1" / "profile"
    gen2_file = root_dir / "generation-2" / "profile"
    gen1_bytes = gen1_file.read_bytes()
    gen2_bytes = gen2_file.read_bytes()

    # 1a. Corrupt backup (gen 1), valid primary (gen 2) -> loads primary cleanly!
    gen1_file.write_text("corrupt-backup", encoding="utf-8")
    info_bad_backup = restart_twice_and_compare(godot, game_arg, script_arg, c_env, False, f"{platform_label}_bad_backup")
    assert info_bad_backup["status"] == "loaded" and info_bad_backup["settings"]["step"] == 2
    gen1_file.write_bytes(gen1_bytes)

    # 1b. Corrupt primary (gen 2), valid backup (gen 1) -> recovers gen 1 -> repair commit -> restart twice!
    gen2_file.write_text("corrupt-primary", encoding="utf-8")
    info_rec = restart_twice_and_compare(godot, game_arg, script_arg, c_env, False, f"{platform_label}_corrupt_primary")
    assert info_rec["status"] == "recovered" and info_rec["settings"]["step"] == 1
    rc, log, rep = run_driver(godot, game_arg, script_arg, c_env, "repair_commit", ("--marker", "77"))
    assert rc == 0 and rep["REPAIR"]["ok"] and rep["REPAIR"]["load_status"] == "recovered", log
    info_repaired = restart_twice_and_compare(godot, game_arg, script_arg, c_env, False, f"{platform_label}_repaired")
    assert info_repaired["status"] == "loaded" and info_repaired["generations"] == [1, 3]

    # 1c. Both primary & backup corrupt -> fail closed (status=invalid, empty, current=false)!
    (root_dir / "generation-1" / "profile").write_text("corrupt-1", encoding="utf-8")
    (root_dir / "generation-3" / "profile").write_text("corrupt-3", encoding="utf-8")
    rc, log, both_bad = run_driver(godot, game_arg, script_arg, c_env, "inspect")
    assert rc == 0, log
    assert_no_engine_errors(log, f"{platform_label}_both_corrupt")
    assert both_bad["INSPECT"]["status"] == "invalid" and both_bad["INSPECT"]["empty"] and not both_bad["INSPECT"]["current"]

    # Verify legacy city-1 and city-2 untouched.
    for legacy in ("city-1", "city-2"):
        assert (user_dir / legacy / "save.json").read_text(encoding="utf-8") == f'{{"legacy":"{legacy}"}}'
    out["corrupt_recovery_and_legacy"] = {"repaired_gens": info_repaired["generations"], "both_corrupt": both_bad["INSPECT"]["status"]}

    # 2. Unavailable user:// (blocked by regular file) -> fail closed, ZERO SCRIPT ERROR!
    u_home = scratch / f"m2_unavail_user_{platform_label}"
    clean_dir(u_home)
    u_home.mkdir(parents=True)
    (u_home / "ultimate-encounter-test").write_text("not a directory", encoding="utf-8")
    rc, log, u_data = run_driver(godot, game_arg, script_arg, make_env(u_home), "inspect")
    assert rc == 0 and "SCRIPT ERROR:" not in log, f"Unavailable user:// crashed on {platform_label}:\n{log}"
    assert u_data["INSPECT"]["status"] == "invalid" and u_data["INSPECT"]["empty"]
    out["unavailable_user_dir"] = u_data["INSPECT"]["status"]

    # 3. Unreadable ROOT & Read-only ROOT!
    p_home = scratch / f"m3_perms_{platform_label}"
    clean_dir(p_home)
    p_home.mkdir(parents=True)
    p_env = make_env(p_home)
    rc, log, _ = run_driver(godot, game_arg, script_arg, p_env, "seed_base")
    assert rc == 0, log
    p_root = p_home / "ultimate-encounter-test" / "ultimate-v3"
    # 3a. Unreadable ROOT -> must fail closed (invalid), NEVER claim fresh!
    try:
        if is_win:
            subprocess.run(["icacls.exe", to_win_path(p_root), "/deny", f"{win_user}:(R,RD)"],
                           stdin=subprocess.DEVNULL, check=True, capture_output=True)
        else:
            os.chmod(p_root, 0o000)
        rc, log, unr = run_driver(godot, game_arg, script_arg, p_env, "inspect")
        assert rc == 0 and "SCRIPT ERROR:" not in log, log
        assert unr["INSPECT"]["status"] == "invalid" and unr["INSPECT"]["empty"], f"Unreadable ROOT did not fail closed: {unr}"
    finally:
        if is_win:
            subprocess.run(["icacls.exe", to_win_path(p_root), "/remove:d", win_user, "/L"],
                           stdin=subprocess.DEVNULL, capture_output=True)
        else:
            os.chmod(p_root, 0o700)

    # 3b. Read-only ROOT -> load succeeds, commit fails with io_error, prior generation intact!
    try:
        if is_win:
            subprocess.run(
                ["icacls.exe", to_win_path(p_root), "/inheritance:r", "/grant:r", f"{win_user}:(OI)(CI)(RX)"],
                stdin=subprocess.DEVNULL, check=True, capture_output=True,
            )
        else:
            os.chmod(p_root, 0o555)
        rc, log, ro = run_driver(godot, game_arg, script_arg, p_env, "readonly_check")
        assert rc == 0 and "SCRIPT ERROR:" not in log, log
        rinfo = ro["READONLY"]
        assert rinfo["load_status"] == "loaded" and not rinfo["committed"] and rinfo["commit_status"] == "io_error"
        assert rinfo["before_digest"] == rinfo["after_digest"] and rinfo["before_digest"]
    finally:
        if is_win:
            subprocess.run(["icacls.exe", to_win_path(p_root), "/reset", "/T", "/L", "/Q"],
                           stdin=subprocess.DEVNULL, capture_output=True)
        else:
            os.chmod(p_root, 0o700)
    out["permissions"] = {"unreadable": "invalid", "readonly_commit": "io_error"}

    # 4. Indirect path (.. + spaces + Unicode) + symlink/NTFS-junction rejection!
    ind_base = scratch / f"m4_indirect_{platform_label}"
    clean_dir(ind_base)
    (ind_base / "parent").mkdir(parents=True)
    (ind_base / "generation-99").mkdir()
    real_home = ind_base / "private profile 夜"
    real_home.mkdir()
    if is_win:
        ind_appdata_str = to_win_path(ind_base) + r"\parent\..\private profile 夜"
        ind_env = win_env(ind_appdata_str)
    else:
        ind_path_str = str(ind_base / "parent" / ".." / "private profile 夜")
        ind_env = dict(os.environ, HOME=ind_path_str, XDG_DATA_HOME=ind_path_str,
                       XDG_CONFIG_HOME=ind_path_str, XDG_CACHE_HOME=ind_path_str)

    # 4a. Storage + storage_edges + title options inside indirect Unicode path!
    for rel_test, marker, extra_flags in (
        ("tests/archive/storage.gd", "PASS storage", ()),
        ("tests/archive/storage_edges.gd", "PASS storage edges", ()),
        ("tests/access/title.gd", "PASS title options", ("--", "--home")),
    ):
        sub_home = ind_base / "private profile 夜" / Path(rel_test).stem
        sub_home.mkdir(parents=True, exist_ok=True)
        if is_win:
            sub_ind_str = f"{to_win_path(ind_base)}\\parent\\..\\private profile 夜\\{Path(rel_test).stem}"
            sub_env = win_env(sub_ind_str)
            win_copy = scratch / f"win_ind_{Path(rel_test).stem}.gd"
            shutil.copyfile(REPO_ROOT / rel_test, win_copy)
            s_arg = to_win_path(win_copy)
        else:
            sub_ind_str = str(ind_base / "parent" / ".." / "private profile 夜" / Path(rel_test).stem)
            sub_env = dict(os.environ, HOME=sub_ind_str, XDG_DATA_HOME=sub_ind_str,
                           XDG_CONFIG_HOME=sub_ind_str, XDG_CACHE_HOME=sub_ind_str)
            s_arg = str(REPO_ROOT / rel_test)
        r_st = subprocess.run([godot, "--headless", "--path", game_arg, "--script", s_arg, *extra_flags],
                              env=sub_env, cwd=str(ind_base), stdin=subprocess.DEVNULL,
                              capture_output=True, text=True, timeout=60)
        assert r_st.returncode == 0 and marker in r_st.stdout and "ERROR:" not in (r_st.stdout + r_st.stderr), (
            f"{rel_test} failed in indirect Unicode path on {platform_label}:\n{r_st.stdout}\n{r_st.stderr}"
        )
        assert (ind_base / "generation-99").is_dir(), "CWD generation-99 was disturbed!"
        if rel_test != "tests/archive/storage_edges.gd":
            assert list((sub_home / "ultimate-encounter-test" / "ultimate-v3").glob("generation-*/profile")), (
                f"Profile not under Unicode dir for {rel_test}!"
            )

    # 4b. Symlink (Linux) / NTFS Directory Junction (Windows) at ROOT and at generation-1 under indirect Unicode path!
    j_target = ind_base / "link_target"
    j_target.mkdir()
    j_root = real_home / "ultimate-encounter-test" / "ultimate-v3"
    (real_home / "ultimate-encounter-test").mkdir(parents=True, exist_ok=True)
    clean_dir(j_root)
    if is_win:
        run_ps(
            'New-Item -ItemType Junction -Path $env:USS_PATH -Target $env:USS_TARGET | Out-Null',
            env_vars={"USS_PATH": to_win_path(j_root), "USS_TARGET": to_win_path(j_target)},
            check=True,
        )
    else:
        os.symlink(j_target, j_root)
    rc, log, link_info = run_driver(godot, game_arg, script_arg, ind_env, "inspect", cwd=str(ind_base))
    assert rc == 0 and "SCRIPT ERROR:" not in log, log
    assert link_info["INSPECT"]["status"] == "invalid" and link_info["INSPECT"]["empty"], f"ROOT link not rejected on {platform_label}: {link_info}"
    assert not any(j_target.iterdir()), "ROOT link target directory was written to!"

    # Also test link/junction at generation-1 inside a real ultimate-v3 root!
    clean_dir(j_root)
    j_root.mkdir(parents=True)
    j_gen1 = j_root / "generation-1"
    if is_win:
        run_ps(
            'New-Item -ItemType Junction -Path $env:USS_PATH -Target $env:USS_TARGET | Out-Null',
            env_vars={"USS_PATH": to_win_path(j_gen1), "USS_TARGET": to_win_path(j_target)},
            check=True,
        )
    else:
        os.symlink(j_target, j_gen1)
    rc, log, glink_info = run_driver(godot, game_arg, script_arg, ind_env, "inspect", cwd=str(ind_base))
    assert rc == 0 and "SCRIPT ERROR:" not in log, log
    assert glink_info["INSPECT"]["status"] == "invalid" and glink_info["INSPECT"]["empty"], f"gen-1 link not rejected on {platform_label}: {glink_info}"
    clean_dir(ind_base)
    out["indirect_unicode_and_link"] = "PASS"
    print(f"PASS {platform_label} OS matrix (corrupt/repair/both-bad/unavail/perms/indirect-Unicode/link/legacy)")
    return out


def run_civicpulse_exe_check(civic_exe: Path, win_scratch: Path, win_user: str) -> dict:
    """Exercise the real shipped Windows CivicPulse.exe binary + exact-PID taskkill /F + 2x restart."""
    home = win_scratch / "w_civic_exe_home"
    force_clean_win_dir(home, win_user)
    home.mkdir(parents=True)
    env = win_env(to_win_path(home))
    # Boot 1: spawn CivicPulse.exe via .NET ProcessStartInfo so we capture its exact
    # Windows PID and live flushed stdout without ever using process-wide /IM kills.
    ps_script = (
        "$psi = New-Object System.Diagnostics.ProcessStartInfo; "
        "$psi.FileName = $env:USS_EXE; "
        "$psi.Arguments = '--headless -- --home'; "
        "$psi.UseShellExecute = $false; "
        "$psi.RedirectStandardOutput = $true; "
        "$psi.RedirectStandardError = $true; "
        "$psi.CreateNoWindow = $true; "
        "$p = [System.Diagnostics.Process]::Start($psi); "
        "[Console]::Out.WriteLine('CIVIC_PID ' + $p.Id); "
        "[Console]::Out.Flush(); "
        "while ($null -ne ($line = $p.StandardOutput.ReadLine())) { "
        "  [Console]::Out.WriteLine($line); "
        "  [Console]::Out.Flush(); "
        "} "
        "$p.WaitForExit(); "
        "exit $p.ExitCode"
    )
    spawn_env = dict(env)
    spawn_env["USS_EXE"] = to_win_path(civic_exe)
    spawn_env["WSLENV"] = spawn_env["WSLENV"] + ":USS_EXE"
    encoded = base64.b64encode(ps_script.encode("utf-16-le")).decode("ascii")
    proc = subprocess.Popen(
        ["powershell.exe", "-NoProfile", "-EncodedCommand", encoded],
        env=spawn_env, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
        text=True, bufsize=1,
    )
    win_pid = None
    ready_seen = False
    tk_rc = -1
    tk_out = ""
    rc_killed = 0
    try:
        assert proc.stdout is not None
        deadline = time.monotonic() + 45.0
        while time.monotonic() < deadline:
            line = proc.stdout.readline()
            if not line:
                break
            line = line.rstrip("\r\n")
            if line.startswith("CIVIC_PID "):
                win_pid = int(line.split()[1])
            elif "READY Civic Pulse " in line:
                ready_seen = True
                break
        if not win_pid or not ready_seen:
            stderr_rest = proc.stderr.read() if proc.stderr else ""
            raise AssertionError(
                f"CivicPulse.exe did not emit CIVIC_PID and READY before kill (pid={win_pid}, ready={ready_seen}): {stderr_rest}"
            )
        early_rc = proc.poll()
        if early_rc is not None:
            raise AssertionError(f"CivicPulse.exe (pid={win_pid}) exited before forced termination (rc={early_rc})")
        # Force-kill ONLY the exact spawned child PID via taskkill /F /PID!
        tk = subprocess.run(
            ["taskkill.exe", "/F", "/PID", str(win_pid)],
            stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=15,
        )
        tk_rc = tk.returncode
        tk_out = (tk.stdout + tk.stderr).strip()
        try:
            rc_killed = proc.wait(timeout=15)
        except subprocess.TimeoutExpired:
            proc.kill()
            proc.wait(timeout=10)
            raise AssertionError(f"CivicPulse.exe (pid={win_pid}) did not exit after taskkill /F: {tk_out}")
        assert tk_rc == 0, f"taskkill /F /PID {win_pid} failed for CivicPulse.exe (rc={tk_rc}): {tk_out}"
        assert rc_killed != 0, f"CivicPulse.exe (pid={win_pid}) exited cleanly (0) instead of forced termination"
    finally:
        if win_pid and tk_rc != 0:
            subprocess.run(["taskkill.exe", "/F", "/PID", str(win_pid)],
                           stdin=subprocess.DEVNULL, capture_output=True, timeout=10)
        if proc.poll() is None:
            proc.kill()
            proc.wait(timeout=10)

    # Restart TWICE cleanly with --quit-after 20 and confirm identical READY digest.
    restarts = []
    for _n in (1, 2):
        r = subprocess.run(
            [str(civic_exe), "--headless", "--quit-after", "20", "--", "--home"],
            env=env, stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=45,
        )
        assert r.returncode == 0 and "READY Civic Pulse " in r.stdout and "SCRIPT ERROR:" not in (r.stdout + r.stderr), r.stdout + r.stderr
        ready_line = [l.strip() for l in r.stdout.splitlines() if "READY Civic Pulse " in l][0]
        restarts.append(ready_line)
    assert restarts[0] == restarts[1], f"CivicPulse.exe restart mismatch: {restarts}"
    print(f"PASS CivicPulse.exe standalone exact-PID ({win_pid}) TerminateProcess + 2x clean restart")
    return {
        "win_pid": win_pid, "ready_before_kill": ready_seen,
        "taskkill_rc": tk_rc, "taskkill_out": tk_out, "proc_rc": rc_killed, "restarts": restarts,
    }


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot-win", required=True, help="Path to native Windows Godot console executable")
    parser.add_argument("--win-game", required=True, type=Path, help="Staged game dir on Windows NTFS")
    parser.add_argument("--win-scratch", required=True, type=Path, help="Disposable Windows NTFS scratch directory")
    parser.add_argument("--godot-linux", help="Optional path to Linux Godot executable for Linux OS matrix")
    parser.add_argument("--linux-game", type=Path, help="Optional staged game dir on Linux")
    parser.add_argument("--civic-exe", type=Path, help="Optional unpacked CivicPulse.exe binary path")
    parser.add_argument("--report", type=Path, help="Optional path to write private JSON evidence report")
    args = parser.parse_args()

    win_user = get_win_username()
    args.win_scratch.mkdir(parents=True, exist_ok=True)
    report = {
        "schema": "uss-profile-crash-recovery-001",
        "date": DATE,
        "seed": RUN_SEED,
        "script_hashes": {
            name: sha256_file(args.win_game / name)
            for name in ("archive.gd", "journal.gd", "receipt.gd", "tape.gd", "playback.gd", "awards.gd")
        },
    }
    report["windows_forced_termination"] = run_windows_crash_suite(
        args.godot_win, args.win_game, args.win_scratch, win_user
    )
    report["windows_os_matrix"] = run_os_matrix(
        "windows", args.godot_win, args.win_game, args.win_scratch, win_user=win_user
    )
    if args.godot_linux and args.linux_game:
        with tempfile.TemporaryDirectory() as lin_scratch:
            report["linux_os_matrix"] = run_os_matrix(
                "linux", args.godot_linux, args.linux_game, Path(lin_scratch)
            )
    if args.civic_exe and args.civic_exe.is_file():
        report["civic_exe"] = run_civicpulse_exe_check(args.civic_exe, args.win_scratch, win_user)

    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
        print(f"REPORT written to {args.report} (sha256={sha256_file(args.report)})")
    print("PASS windows_crash_recovery")


if __name__ == "__main__":
    main()
