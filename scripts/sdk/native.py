"""Offline Windows sample cooking and repeatable, isolated executable runs."""
from pathlib import Path
import argparse, json, os, subprocess, sys
from contextlib import contextmanager
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT))
from scripts.sdk import measure, creator
from scripts import verify_build as v, audit_package

def prepare(editor,dist,out,cap):
    out.mkdir(parents=True)
    for d in ("Templates","Kits"):(dist/d).mkdir()
    cmd=[str(editor),"--headless","--main-pack",str(dist/"CreatorStudio.pck"),"--log-file",str(out/"examples.log"),
        "--script",str(ROOT/"scripts/sdk/examples.gd"),"--",str(dist),str(cap)]
    subprocess.run(cmd,cwd=out,env=v.isolated_environment(out/"profile"),check=True,timeout=90)
    text=(out/"examples.log").read_text()
    if "PASS SDK examples" not in text or any(s in text for s in v.DIAGNOSTICS):raise ValueError(text)
    print(audit_package.audit_notices((dist/"Godot-notices.json").read_bytes()).keys())
    assert len(list((dist/"Kits").glob("*.usskit")))==4


@contextmanager
def telemetry(out):
    """Optional NVIDIA driver utility. Only the measured process owns the simulation."""
    tool=Path(os.environ.get("SystemRoot", ""))/"System32/nvidia-smi.exe"
    if not tool.is_file():
        yield
        return
    fields="timestamp,name,driver_version,memory.total,memory.used,temperature.gpu,power.draw,utilization.gpu,clocks.gr,clocks.mem"
    with (out/"gpu.csv").open("xb") as log:
        child=subprocess.Popen([str(tool),"--query-gpu="+fields,"--format=csv","--loop=5"],
                               stdout=log,stderr=subprocess.STDOUT,cwd=out)
        try:
            yield
        finally:
            if child.poll() is None:
                child.terminate()
            child.wait(timeout=15)

def run(dist,out,purpose,kits=None):
    out.mkdir(parents=True)
    # Examples mode reads independently built kits from a folder outside the candidate.
    # The game runs the proof journey against them; no stock oracle covers their operation.
    env=creator.review_environment(out/"home",purpose,kits)
    profile=out/"home/ultimate-encounter-test"
    profile.mkdir()
    (profile/"sdk-test-profile").touch()
    log=out/"native.log"
    modes={"proof":240,"examples":240,"sample":120,"cards":500,"bench":780,"soak":2600}
    render=["--rendering-driver","vulkan","--disable-vsync","--windowed","--position","-2000,-1800","--resolution",
            "1920x1080" if purpose=="cards" else "320x180"]
    review="proof" if purpose=="examples" else purpose
    cmd=[str(dist/"CivicPulse.exe"),*(["--headless"] if review=="proof" else render),"--audio-driver","Dummy","--log-file",str(log),"--","--sdk-review",review]
    files={p.name:v.digest(p) for p in sorted(dist.rglob("*")) if p.is_file() and p.suffix in (".pck",".exe",".usskit")}
    if purpose=="examples":
        files.update({"kits/"+p.name:v.digest(p) for p in sorted(kits.glob("*.usskit"))})
    (out/"inputs.json").write_text(json.dumps(files,indent=2))
    if purpose in ("soak","sample","bench"):
        with telemetry(out):
            measure.monitor(cmd,out,modes[purpose],1,env)
    else:
        measure.monitor(cmd,out,modes[purpose],1,env)
    text=log.read_text(encoding="utf8")
    if "PASS SDK native "+purpose not in text or any(s in text for s in v.DIAGNOSTICS) or "FAIL " in text:
        raise ValueError(text[-1000:])
    print(text[-500:])

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("purpose",choices=["prepare","proof","examples","cards","bench","soak","sample"])
    for name in ("dist","out","editor","cap","kits"):parser.add_argument("--"+name,type=Path,required=name in ("dist","out"))
    args=parser.parse_args()
    if args.purpose=="prepare":prepare(args.editor.resolve(),args.dist.resolve(),args.out.resolve(),args.cap.resolve())
    else:run(args.dist.resolve(),args.out.resolve(),args.purpose,args.kits.resolve() if args.kits else None)
