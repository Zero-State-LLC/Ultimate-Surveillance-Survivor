"""Run a pinned executable and sample its own process memory outside the render loop."""
from pathlib import Path
import csv, ctypes, json, os, subprocess, time, sys
from ctypes import wintypes
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT))
from scripts import verify_build as v

class Counters(ctypes.Structure):
    _fields_=[('cb',wintypes.DWORD),('faults',wintypes.DWORD)]+[(k,ctypes.c_size_t) for k in
        ['peak_rss','rss','peak_paged','paged','peak_pool','pool','page_file','peak_file','private']]

def monitor(cmd,out,timeout,step=2,env=None):
    out.mkdir(parents=True,exist_ok=True)
    if not env: env=v.isolated_environment(out/'home')
    (out/'command.json').write_text(json.dumps(cmd,indent=2),encoding='utf8')
    sample=ctypes.windll.psapi.GetProcessMemoryInfo
    sample.argtypes=[wintypes.HANDLE,ctypes.POINTER(Counters),wintypes.DWORD]
    t=time.monotonic()
    with (out/'working-set.csv').open('x',newline='') as f,(out/'process.log').open('xb') as log:
        w=csv.writer(f)
        w.writerow(['seconds','pid','rss','peak_rss','private'])
        with subprocess.Popen(cmd,env=env,cwd=out,stdout=log,stderr=subprocess.STDOUT) as process:
            try:
                while process.poll() is None:
                    mark=time.monotonic()-t
                    c=Counters()
                    c.cb=ctypes.sizeof(c)
                    if sample(int(process._handle),ctypes.byref(c),c.cb):
                        w.writerow([round(mark,3),process.pid,c.rss,c.peak_rss,c.private])
                        f.flush()
                    if mark>timeout:
                        raise TimeoutError('Capture timed out')
                    try:process.wait(step)
                    except subprocess.TimeoutExpired:pass
            finally:
                if process.poll() is None:process.kill()
            if process.returncode:
                raise RuntimeError(str(process.returncode))
    print('Process exit 0',round(time.monotonic()-t,2),'seconds',flush=True)

def density(editor,pack,out,seconds,preset="high",decorations=0,warm=60):
    # Equivalent rendering workload. Replace only tasklist sampling with an external
    # handle to this exact process, because synchronous OS.execute stalls on this host.
    out.mkdir(parents=True)
    original=ROOT/'tests/density/native_density_bench.gd'
    src=original.read_text(encoding='utf8')
    src=src.replace('const Metrics := preload("res://review_metrics.gd")','const Metrics := preload("'+(out/'metrics.gd').as_posix()+'")')
    metrics=(ROOT/'lab/encounter/review_metrics.gd').read_text(encoding='utf8')
    before,after=metrics.split('static func _windows_rss_bytes() -> Variant:')
    metrics=before+'static func _windows_rss_bytes() -> Variant:\n\treturn null\n'
    (out/'metrics.gd').write_text(metrics,encoding='utf8')
    if preset not in ("high","performance") or decorations not in (0,10000,100000):
        raise ValueError("Choose a documented preset and stress count")
    if decorations:
        helper=(ROOT/'scripts/sdk/stress.gd').as_posix()
        call='\tvar n = load("'+helper+'").install(game,focus,'+str(decorations)+')\n\tif n != '+str(decorations)+':\n\t\tquit(1)\n\t\treturn\n'
        src=src.replace('\tvar win_sz: Vector2i',call+'\tvar win_sz: Vector2i',1)
    (out/'density.gd').write_text(src,encoding='utf8')
    (out/'pin.json').write_text(json.dumps(dict(pack=v.digest(pack),driver=v.digest(original),editor=v.digest(editor)),indent=2))
    cmd=[str(editor),'--main-pack',str(pack),'--rendering-driver','vulkan','--disable-vsync','--audio-driver','Dummy','--log-file',str(out/'gpu.log'),'--resolution','2560x1440' if preset=='high' else '1920x1080','--windowed','--position','-3000,-2000','--script',str(out/'density.gd'),'--','--preset',preset,'--frames','240','--warmup-seconds',str(warm),'--soak-seconds',str(seconds),'--json-out',str(out/'summary.json'),'--screenshot',str(out/'density.png')]
    monitor(cmd,out,seconds+160)
    assert (out/'summary.json').exists()
    results=json.loads((out/'summary.json').read_bytes())
    if decorations and f'STRESS distributed {decorations} in 100 chunks' not in (out/'gpu.log').read_text(encoding="utf8"):
        raise ValueError("Missing stress population")
    print(preset,decorations,results.get("vat_1000_proj_250",results).get("p95_ms"),flush=True)

if __name__=='__main__':
    density(*[Path(arg).resolve() for arg in sys.argv[1:4]],int(sys.argv[4]),*(sys.argv[5:6]),*[int(x) for x in sys.argv[6:8]])
