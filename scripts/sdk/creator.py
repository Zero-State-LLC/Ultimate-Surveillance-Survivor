"""Build the committed creator examples with the exported Creator Studio command line.

    python -B scripts/sdk/creator.py --dist CANDIDATE/Windows --out NEW_FOLDER

Each step runs CreatorStudio.exe --headless -- --sdk ... with its own empty profile,
exactly as a creator would from PowerShell. Output stays outside the checkout.
"""
from pathlib import Path
import argparse, hashlib, json, subprocess, sys
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT))
from scripts import verify_build as v

SOURCES={"city":"sdk/examples/lantern-locks/city.json","courier":"sdk/examples/lamplighter/courier.json"}
PART={"script":"sdk/examples/lamplighter/lantern.py","socket":"chest"}
PREFIX="USS_SDK "


def canonical(value):
    return json.dumps(value,ensure_ascii=False,sort_keys=True,separators=(",",":")).encode()


def sha(value):
    return hashlib.sha256(canonical(value)).hexdigest()


def sdk_result(text):
    """The JSON result on the CLI's final USS_SDK line."""
    rows=[line[len(PREFIX):] for line in text.splitlines() if line.startswith(PREFIX)]
    if not rows:
        raise ValueError("No USS_SDK result line")
    return json.loads(rows[-1])


def tamper(data):
    """Edit one declared value but keep the canonical envelope and the old digest."""
    kit=json.loads(data)
    d=kit["project"]["declaration"]
    if kit["project"]["manifest"]["type"]=="city":
        d["districts"][0]["height"]^=1
    elif d["parts"]:
        d["parts"][0]["vertices"][1]+=1 if d["parts"][0]["vertices"][1]<0 else -1
    else:
        d["palette"]="moss" if d["palette"]!="moss" else "slate"
    return canonical(kit)


def compare_builds(a,b,templates):
    """Two clean builds must agree byte for byte and share no digest with a stock template."""
    problems=[]
    if not a or not b:
        problems.append("empty build")
    if set(a)!=set(b):
        problems.append("different kit files %s %s"%(sorted(a),sorted(b)))
    for name in sorted(set(a)&set(b)):
        for key in ("file","sha256"):
            if a[name][key]!=b[name][key]:
                problems.append("%s %s differs between builds"%(name,key))
            if a[name][key] in templates:
                problems.append("%s %s matches a stock template"%(name,key))
    return problems


def loaded_problems(log,names,look,part_sha,triangles,oracle):
    """Check the examples proof printed what the example kits contain.

    look is the courier's [palette, shape, socket] from its committed source."""
    problems=[]
    lines=log.splitlines()
    def line(prefix):
        found=[x for x in lines if x.startswith(prefix)]
        return found[-1][len(prefix):] if found else None
    city=line("LOADED city ")
    if city is None or json.loads(city)!=names:
        problems.append("HUD district names %s, expected %s"%(city,names))
    if line("LOADED streets ")!="7":
        problems.append("expected seven creator street tiles")
    courier=(line("LOADED courier ") or "").split()
    if courier[:3]!=list(look) or len(courier)!=8 or courier[3]!=part_sha or courier[4:]!=["triangles",str(triangles),"of",str(triangles)]:
        problems.append("courier %s, expected %s %s with %d triangles"%(courier,look,part_sha,triangles))
    extracted=(line("EXTRACTED ") or "").split()
    if len(extracted)<2 or extracted[1]!=oracle:
        problems.append("native kernel digest %s, expected %s"%(extracted[1:2],oracle))
    if (line("REJECTED ") or "").split()[:1]!=["checksum"]:
        problems.append("the tampered copy was not rejected by the checksum")
    if "PASS SDK native examples" not in lines:
        problems.append("missing PASS SDK native examples")
    return problems


def review_environment(home,purpose,kits=None):
    """Disposable profile for scripts/sdk/native.py. Only the examples mode sees a kit folder."""
    env=v.isolated_environment(home)
    env["USS_SDK_REVIEW"]="disposable-001"
    # A folder left in the caller's shell must not turn the stock proof into the examples proof.
    env.pop("USS_SDK_REVIEW_KITS",None)
    if purpose=="examples":
        if not kits or not Path(kits).is_dir() or not list(Path(kits).glob("*.usskit")):
            raise ValueError("examples requires --kits with the built .usskit files")
        env["USS_SDK_REVIEW_KITS"]=str(kits)
    return env


def check_result(out,label,options,code,text,expect=0):
    """Record one CLI result in cli.jsonl, then require the expected exit, verdict and a clean log."""
    try:
        result=sdk_result(text)
    except ValueError:
        result=None
    with (out/"cli.jsonl").open("a",encoding="utf8") as rows:
        rows.write(json.dumps({"label":label,"options":[str(o) for o in options],"exit":code,"result":result})+"\n")
    if result is None or code!=expect or bool(result.get("ok"))!=(expect==0) or any(s in text for s in v.DIAGNOSTICS):
        raise ValueError("%s: exit %d %s"%(label,code,json.dumps(result)))
    return result


def studio(exe,out,label,*options,expect=0):
    """Run one documented CLI command and return its parsed result."""
    profile=out/"profiles"/label
    log=out/"logs"/(label+".log")
    log.parent.mkdir(parents=True,exist_ok=True)
    env=v.isolated_environment(profile)
    command=[str(exe),"--headless","--log-file",str(log),"--","--sdk",*map(str,options)]
    p=subprocess.run(command,cwd=profile,env=env,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,timeout=180)
    text=log.read_text(encoding="utf8",errors="replace") if log.is_file() else ""
    return check_result(out,label,options,p.returncode,text,expect)


def build(dist,out):
    if out.exists() or out.resolve().is_relative_to(ROOT):
        raise ValueError("Choose a fresh output folder outside the source checkout")
    exe=(dist/"CreatorStudio.exe").resolve()
    kits,work=out/"kits",out/"work"
    kits.mkdir(parents=True)
    work.mkdir()
    built={}
    def kit(label,project_file,source):
        name=json.loads(source.read_bytes())["manifest"]["name"]+".usskit"
        packed=studio(exe,out,label+"-pack","pack",project_file,kits/name)
        checked=studio(exe,out,label+"-check","validate",kits/name)
        if packed!=checked:
            raise ValueError(label+" pack and validate disagree")
        built[name]={"file":v.digest(kits/name),"sha256":checked["sha256"],"slot":checked["slot"]}
        return json.loads((kits/name).read_bytes())
    city=ROOT/SOURCES["city"]
    first=studio(exe,out,"city-validate","validate",city)
    data=kit("city",city,city)
    source=json.loads(city.read_bytes())
    # The package is the creator's file, canonically encoded, and nothing else.
    if data["project"]!=source or sha(source)!=first["sha256"] or first["sha256"]!=data["sha256"]:
        raise ValueError("city package does not match the committed source")
    glb=work/"lantern.glb"
    made=subprocess.run([sys.executable,"-B",str(ROOT/PART["script"]),str(glb)],check=True,timeout=60,
                        capture_output=True,text=True,cwd=work)
    part=json.loads(made.stdout.strip().splitlines()[-1])
    courier=ROOT/SOURCES["courier"]
    studio(exe,out,"courier-validate","validate",courier)
    cooked=work/"lamplighter-cooked.json"
    studio(exe,out,"courier-cook","cook",courier,glb,PART["socket"],cooked)
    data=kit("courier",cooked,courier)
    source=json.loads(courier.read_bytes())
    parts=data["project"]["declaration"]["parts"]
    if len(parts)!=1 or parts[0]["sha256"]!=v.digest(glb) or parts[0]["bone"]!=PART["socket"]:
        raise ValueError("courier package does not carry the generated part")
    if {**data["project"],"declaration":{**data["project"]["declaration"],"parts":[]}}!=source:
        raise ValueError("courier package differs from the committed source beyond the cooked part")
    record={"kits":built,"part":{**part,"file":v.digest(glb),"triangles":len(parts[0]["indices"])//3},
            "studio":v.digest(exe),"studio_pck":v.digest(dist/"CreatorStudio.pck")}
    (out/"build.json").write_text(json.dumps(record,indent=2)+"\n",encoding="utf8")
    for name,row in sorted(built.items()):
        print("KIT",row["slot"],row["sha256"],row["file"],name,flush=True)
    return record


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dist",type=Path,required=True)
    parser.add_argument("--out",type=Path,required=True)
    args=parser.parse_args()
    build(args.dist.resolve(),args.out.resolve())
