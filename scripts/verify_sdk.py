"""P6 · SDK-A01–12. One-line Creator SDK gate for a private Windows candidate.

    python -B scripts/verify_sdk.py --editor ENGINE/Godot_v4.7.2-stable_win64_console.exe --out NEW_FOLDER [--blender BLENDER.exe | --cap Breakwater.glb] [--jobs 4]

Runs the schema and example-helper tests, builds the candidate, runs the source and pack SDK suite,
rebuilds the stock template kits, exercises the documented Creator Studio
commands, builds the committed creator examples twice through the exported CLI,
checks that tampered copies are rejected, and runs the stock and examples native
proofs. Every step writes logs under NEW_FOLDER, which must be outside the checkout.
Prints one final PASS or FAIL line and exits 0 or 1.
"""
from pathlib import Path
import argparse, json, subprocess, sys, time, traceback
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT))
from scripts import verify_build as v
from scripts.sdk import creator

# docs/sdk/characters.md: harbor_cap.py sample output with Blender 5.3.0.
CAP_SHA256="d83530275beeec20b3a57b2e7ee3efa85c8513a87a4f20aff785c50c7d7b099c"
BLENDER=Path("C:/Program Files/Blender Foundation/Blender 5.3/blender.exe")


class Gate:
    def __init__(self,out):
        self.out=out
        self.steps=[]

    def step(self,name,action):
        start=time.time()
        row={"step":name}
        try:
            row["result"]=action()
            row["ok"]=True
        except Exception as e:
            row.update(ok=False,error="%s: %s"%(type(e).__name__,e),trace=traceback.format_exc()[-2000:])
        row["seconds"]=round(time.time()-start,1)
        self.steps.append(row)
        (self.out/"verify-sdk.json").write_text(json.dumps(self.steps,indent=2,ensure_ascii=False,default=str)+"\n",encoding="utf8")
        print("STEP",name,"ok" if row["ok"] else "FAILED "+row["error"],row["seconds"],flush=True)
        if not row["ok"]:
            raise SystemExit(row)
        return row["result"]

    def python(self,name,*args,timeout=7200):
        log=self.out/"logs"/(name+".log")
        log.parent.mkdir(parents=True,exist_ok=True)
        with log.open("xb") as stream:
            p=subprocess.run([sys.executable,"-B",*map(str,args)],cwd=ROOT,stdout=stream,stderr=subprocess.STDOUT,timeout=timeout)
        text=log.read_text(encoding="utf8",errors="replace")
        if p.returncode:
            raise ValueError("exit %d: %s"%(p.returncode,text[-600:]))
        return text


def cap(out,blender,given):
    if given:
        glb=given
    else:
        target=out/"Original"
        log=out/"logs"/"blender.log"
        with log.open("xb") as stream:
            subprocess.run([str(blender),"--background","--factory-startup","--disable-autoexec","--offline-mode",
                            "--python-exit-code","1","--python",str(ROOT/"sdk/blender/harbor_cap.py"),"--","sample",str(target)],
                           cwd=out,env=v.isolated_environment(out/"profiles"/"blender"),stdout=stream,stderr=subprocess.STDOUT,
                           check=True,timeout=300)
        glb=target/"Breakwater.glb"
    if v.digest(glb)!=CAP_SHA256:
        raise ValueError("Breakwater.glb differs from the documented sample "+v.digest(glb))
    return glb


def documented_cli(dist,cli):
    """The Headless Studio sequence from docs/sdk/build.md."""
    exe=dist/"CreatorStudio.exe"
    project,kit=cli/"harbor.json",cli/"city.usskit"
    rows={}
    for label,options in [("doctor",["doctor"]),("new",["new","harbor",project]),("validate",["validate",project]),
                          ("pack",["pack",project,kit]),("validate-kit",["validate",kit]),("probe",["probe","harbor"])]:
        rows[label]=creator.studio(exe,cli,label,*options)
    if not rows["doctor"].get("playtest") or rows["validate-kit"]["sha256"]!=rows["validate"]["sha256"]:
        raise ValueError(rows)
    return rows


def template_digests(dist):
    """File and project digests of every stock template kit, plus the frozen fixtures."""
    found=set()
    for kit in sorted((dist/"Kits").glob("*.usskit")):
        found.add(v.digest(kit))
        found.add(json.loads(kit.read_bytes())["sha256"])
    fixtures=json.loads((ROOT/"tests/sdk/sdk-001.fixtures.json").read_bytes())
    found.update(fixtures[k]["sha256"] for k in ("harbor","player","enemy","boss","pair","courier"))
    if len(found)<8:
        raise ValueError("stock template kits are missing")
    return sorted(found)


def tampering(dist,kits,folder):
    folder.mkdir()
    rows={}
    for kit in sorted(kits.glob("*.usskit")):
        bad=folder/kit.name
        bad.write_bytes(creator.tamper(kit.read_bytes()))
        result=creator.studio(dist/"CreatorStudio.exe",folder,"validate-"+kit.stem.replace(" ","-"),"validate",bad,expect=2)
        if result.get("error",{}).get("code")!="checksum":
            raise ValueError("%s rejected for the wrong reason: %s"%(kit.name,result))
        rows[kit.name]={"exit":2,"error":result["error"],"tampered":v.digest(bad)}
    return rows


def example_oracle(results):
    """The example city's Quick digest from the source and pack runs of tests/sdk/example_city.gd."""
    digests=set()
    for target in ("source","pack"):
        record=json.loads((results/(target+"-example_city.json")).read_text(encoding="utf8"))
        rows=[x.split() for x in record.get("evidence",[]) if x.startswith("EXAMPLE quick ")]
        if not record.get("ok") or len(rows)!=1:
            raise ValueError(target+" example_city run missing")
        digests.add(rows[0][3])
    if len(digests)!=1:
        raise ValueError("source and pack disagree "+str(digests))
    return digests.pop()


def console():
    """Keep the last-line contract on a legacy code page: escape what it cannot print."""
    for stream in (sys.stdout,sys.stderr):
        stream.reconfigure(errors="backslashreplace")


def main():
    console()
    parser=argparse.ArgumentParser(description=__doc__,formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--editor",type=Path,required=True)
    parser.add_argument("--out",type=Path,required=True)
    parser.add_argument("--blender",type=Path,default=BLENDER)
    parser.add_argument("--cap",type=Path)
    parser.add_argument("--jobs",type=int,default=4)
    args=parser.parse_args()
    out=args.out.resolve()
    if out.exists() or out.is_relative_to(ROOT):
        print("FAIL SDK verify: choose a new output folder outside the checkout")
        return 1
    out.mkdir(parents=True)
    editor=args.editor.resolve()
    gate=Gate(out)
    candidate=out/"candidate"
    dist=candidate/"Windows"
    try:
        gate.step("schemas",lambda:gate.python("schemas",ROOT/"tests/sdk/test_schemas.py","-v")[-200:])
        gate.step("unit",lambda:gate.python("unit","-m","unittest","discover","-s",ROOT/"tests","-p","test_sdk_examples.py","-v")[-200:])
        gate.step("build",lambda:gate.python("build",ROOT/"scripts/sdk/build.py","--editor",editor,"--out",candidate)[-400:])
        glb=gate.step("cap",lambda:cap(out,args.blender,args.cap.resolve() if args.cap else None))
        gate.step("suite",lambda:gate.python("suite",ROOT/"scripts/sdk/test.py","--editor",editor,"--build",candidate,
                                            "--out",out/"sdk-results","--glb",glb,"--jobs",args.jobs).splitlines()[-1])
        gate.step("templates",lambda:gate.python("templates",ROOT/"scripts/sdk/native.py","prepare","--editor",editor,
                                                "--cap",glb,"--dist",dist,"--out",out/"templates")[-400:])
        gate.step("cli",lambda:documented_cli(dist,out/"cli"))
        gate.step("observed",lambda:gate.python("observed",ROOT/"tests/sdk/test_schemas.py","--observed",out/"cli",
                                               out/"sdk-results"/"profiles").strip().splitlines())
        stock=set(gate.step("stock",lambda:template_digests(dist)))
        first=gate.step("examples-a",lambda:creator.build(dist,out/"examples-a"))
        second=gate.step("examples-b",lambda:creator.build(dist,out/"examples-b"))
        def repeat():
            problems=creator.compare_builds(first["kits"],second["kits"],stock)
            if problems or first["part"]!=second["part"]:
                raise ValueError(problems or "part differs")
            return {name:row for name,row in first["kits"].items()}
        built=gate.step("repeatable",repeat)
        kits=out/"examples-a"/"kits"
        gate.step("tamper",lambda:tampering(dist,kits,out/"tampered"))
        gate.step("proof",lambda:gate.python("proof",ROOT/"scripts/sdk/native.py","proof","--dist",dist,
                                            "--out",out/"native-proof")[-300:])
        oracle=gate.step("oracle",lambda:example_oracle(out/"sdk-results"))
        def examples():
            gate.python("examples",ROOT/"scripts/sdk/native.py","examples","--dist",dist,"--kits",kits,"--out",out/"native-examples")
            log=(out/"native-examples"/"native.log").read_text(encoding="utf8")
            source=json.loads((ROOT/creator.SOURCES["city"]).read_bytes())
            names=[d["name"] for d in source["declaration"]["districts"]]
            courier=json.loads((ROOT/creator.SOURCES["courier"]).read_bytes())["declaration"]
            look=[courier["palette"],courier["shape"],creator.PART["socket"]]
            problems=creator.loaded_problems(log,names,look,first["part"]["file"],first["part"]["triangles"],oracle)
            inputs=json.loads((out/"native-examples"/"inputs.json").read_text(encoding="utf8"))
            for name,row in built.items():
                if inputs.get("kits/"+name)!=row["file"]:
                    problems.append("native inputs do not name "+name)
            if problems:
                raise ValueError(problems)
            return [x for x in log.splitlines() if x.startswith(("REJECTED","LOADED","EXTRACTED","REPLAY","PASS"))]
        gate.step("examples",examples)
    except SystemExit as failed:
        row=failed.args[0]
        print("FAIL SDK verify",row["step"],row["error"][:300])
        return 1
    summary=" ".join("%s=%s"%(name,row["sha256"][:12]) for name,row in sorted(built.items()))
    print("PASS SDK verify suite schemas unit proof examples",summary,"oracle="+oracle[:12])
    return 0


if __name__=="__main__":
    sys.exit(main())
