"""Isolated checks against an already exported Studio and game. Capture every result."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import argparse, json, os, sys, subprocess, time, ctypes
from ctypes import wintypes
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT))
from scripts import verify_encounter as study
v=study.vb
from scripts.sdk.measure import Counters
from scripts.sdk import creator

def timed_run(command,folder,profile,log):
    env=v.isolated_environment(profile)
    if sys.platform!="win32":
        return subprocess.run(command,cwd=folder,env=env,stdout=log,stderr=subprocess.STDOUT,timeout=360)
    sample=ctypes.windll.psapi.GetProcessMemoryInfo
    sample.argtypes=[wintypes.HANDLE,ctypes.POINTER(Counters),wintypes.DWORD]
    # Use the pinned editor directly so the handle belongs to the rendering process.
    exe=Path(command[0].replace("_console.exe",".exe"))
    v.verify(exe,v.ENGINE["binaries_sha256"][exe.name])
    env["USS_RSS_MONITOR"]="process-handle-001"
    start=time.monotonic()
    with subprocess.Popen([str(exe),*command[1:]],cwd=folder,env=env,stdout=log,stderr=subprocess.STDOUT) as p:
        try:
            published_at=-1.0
            stamp=profile/"tmp"/("working-set-%d.txt"%p.pid)
            with (folder/(profile.name+"-rss.csv")).open("x") as stream:
                stream.write("sec,pid,working_set_bytes\n")
                while p.poll() is None:
                    c=Counters()
                    c.cb=ctypes.sizeof(c)
                    if sample(int(p._handle),ctypes.byref(c),c.cb):
                        # A Windows replace can race a simultaneous metrics read.
                        # Publish at most once a second. The whole high-rate series
                        # stays in the CSV and each published value comes from this PID.
                        now=time.monotonic()-start
                        if c.rss>0 and now-published_at>=1.0:
                            temp=stamp.with_suffix(".part")
                            temp.write_text(str(c.rss),encoding="ascii")
                            try:
                                temp.replace(stamp)
                                published_at=now
                            except PermissionError:
                                pass
                        stream.write(f"{time.monotonic()-start:.3f},{p.pid},{c.rss}\n")
                    if time.monotonic()-start>360:
                        raise TimeoutError("Timed out at 360 s")
                    try:p.wait(.10)
                    except subprocess.TimeoutExpired:pass
        finally:
            if p.poll() is None:p.kill()
        return p

def cases(glb):
    for f in sorted((ROOT/"tests/sdk").glob("*.gd")):
        if f.stem in {"world_pilot","sdk_accept","sdk_perf","capture","studio_capture"}:continue
        args=["--",str(glb)] if glb and f.stem in ("actor_authority","actor_glb","studio_journey") else []
        if f.stem=="example_city":
            args=["--",str(ROOT/creator.SOURCES["city"])]
        yield ("studio" if f.stem.startswith("studio") else "game",f.stem,f,args,None,0)

        if f.stem=="world_run":
            yield ("game","compact_run",f,["--","compact"],None,0)

def run(spec,out,build,editor,target):
    project,name,file,flags,marker,expect=spec
    pack=build/"Windows"/("CivicPulse.pck" if project=="game" else "CreatorStudio.pck")
    label=target+"-"+name
    log=out/(label+".log")
    profile=out/"profiles"/label
    command=[str(editor),"--headless",*(["--path",str(build/project/"src/game")] if target=="source" else ["--main-pack",str(pack)]),
             "--log-file",str(out/(label+"-engine.log")),"--script",str(file),*map(str,flags)]
    if name=="capture-close":command[-1]=str(out/label)
    start=time.time()
    record=dict(label=label,script=file.relative_to(ROOT).as_posix(),test_sha256=v.digest(file),args=list(map(str,flags)),pack=v.digest(pack) if target!="source" else None)
    try:
        with log.open("xb") as f:
            p=timed_run(command,out,profile,f)
        txt=log.read_text(encoding="utf8",errors="replace")
        engine_log=out/(label+"-engine.log")
        if engine_log.exists():
            engine_text=engine_log.read_text(encoding="utf8",errors="replace")
            if not txt.strip():
                txt=engine_text
                log.write_text(txt,encoding="utf8")
            if any(x in engine_text for x in v.DIAGNOSTICS):raise ValueError("engine diagnostic")
        record["exit"]=p.returncode
        if p.returncode!=expect or any(x in txt for x in v.DIAGNOSTICS) or "FAIL " in txt:raise ValueError("unexpected exit or diagnostic")
        if marker:
            record["evidence"]=study.evidence(name,marker,txt)
        else:
            if not ("PASS SDK" in txt or "failures 0" in txt or "Studio journey failures = 0" in txt):
                raise ValueError("missing SDK completion marker")
            record["evidence"]=[x for x in txt.splitlines() if x.startswith(("PASS","SDK","quick ","standard ","Studio journey","Blender triangles","EXAMPLE "))]
        record["ok"]=True
    except Exception as e:record.update(ok=False,error=str(e))
    record.update(elapsed=round(time.time()-start,3),log_sha256=v.digest(log))
    (out/(label+".json")).write_text(json.dumps(record,indent=2,ensure_ascii=False),encoding="utf8")
    print(label,record['ok'],record['elapsed'],flush=True)
    return record

def regression(out):
    tests=[]
    for name,file,marker in study.encounter_cases():
        if name in ("score","audio-score","title-audio","focus"):
            # These explicitly exercise the music module omitted in this build.
            continue
        flags=study.encounter_flags(name,file,out,"cards-"+name)
        tests.append(("game",name,ROOT/file,flags,marker,20 if name=="capture-close" else 0))
    return tests

def main():
    parser=argparse.ArgumentParser()
    for flag in ("editor","build","out","glb"):parser.add_argument("--"+flag,type=Path,required=flag!="glb")
    parser.add_argument("--jobs",type=int,default=3)
    parser.add_argument("--existing",action="store_true")
    parser.add_argument("--only",nargs="+")
    args=parser.parse_args()
    out=args.out.resolve()
    out.mkdir(parents=True)
    specs=list(cases(args.glb.resolve() if args.glb else None)) if not args.existing else regression(out)
    if args.only:specs=[s for s in specs if s[1] in args.only]
    if not specs:raise ValueError("No tests selected")
    jobs=[(s,out,args.build.resolve(),args.editor.resolve(),target) for s in specs for target in ("source","pack")]
    with ThreadPoolExecutor(args.jobs) as pool:
        results=list(pool.map(lambda row:run(*row),jobs))
    mismatch=[a['label'] for a,b in zip(results[::2],results[1::2]) if a.get("evidence")!=b.get("evidence")]
    failed=[r["label"] for r in results if not r["ok"]]
    report=dict(total=len(results),failed=failed,mismatch=mismatch,records=results)
    (out/"report.json").write_text(json.dumps(report,indent=2,ensure_ascii=False),encoding="utf8")
    print(len(results),"cases","failed",failed,"different",mismatch)
    sys.exit(int(bool(failed or mismatch)))

if __name__=="__main__":main()
