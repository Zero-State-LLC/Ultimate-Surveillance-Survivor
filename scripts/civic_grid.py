"""Resume disjoint Standard 003 shards, with strict case and source binding."""
import argparse
from concurrent.futures import ThreadPoolExecutor, as_completed
from hashlib import sha256
import json
import os
from pathlib import Path
import subprocess
import tempfile
import time

if __package__:
    from . import balance as b
else:
    import balance as b

def fingerprint(game, godot):
    h = sha256()
    for path in [*sorted(game.glob("*.gd")), game/"project.godot", b.DRIVER, Path(__file__), Path(b.__file__)]:
        h.update(path.name.encode())
        h.update(sha256(path.read_bytes()).digest())
    return dict(godot=subprocess.check_output([godot, "--version"],timeout=45,text=True).strip(),
                sha256=h.hexdigest(), rules="uss-rules-003")

def attempt(case, args, manifest):
    with tempfile.TemporaryDirectory(dir=args.out) as home:
        env = os.environ.copy()
        for key in "HOME USERPROFILE APPDATA LOCALAPPDATA XDG_DATA_HOME XDG_CONFIG_HOME XDG_CACHE_HOME TMP TEMP".split():
            env[key] = home
        command = [args.godot, "--headless", "--single-threaded-scene", "--path", args.game,
                   "--log-file", Path(home)/"engine.log", "--script",b.DRIVER,"--",*b.GRID[case],"--civic-seam"]
        start=time.monotonic()
        result=subprocess.run(command,cwd=home,env=env,capture_output=True,text=True,timeout=400,
                              creationflags=getattr(subprocess,"BELOW_NORMAL_PRIORITY_CLASS",0))
        rows=[line[8:] for line in result.stdout.splitlines() if line.startswith("ATTEMPT ")]
        if result.returncode or len(rows)!=1 or "ERROR:" in result.stderr+result.stdout:
            raise ValueError((case,result.returncode,result.stdout[-400:],result.stderr[-300:]))
        row=dict(json.loads(rows[0]),case=case,manifest=manifest,wallSeconds=round(time.monotonic()-start,3))
        row["digest"]=b.digest_rows([row])
        validate(row,case,manifest)
        return row

def validate(row,case,manifest):
    if row["case"]!=case or row["manifest"]!=manifest or row["identity"]["rulesetVersion"]!=manifest["rules"]:
        raise ValueError(f"Mismatched case {case}")
    b.check(row)
    if sum(row["districtTicks"].values())!=row["ticks"] or sum(row["damageByKind"].values())!=row["damageTaken"]:
        raise ValueError(f"Invalid totals {case}")

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--game",type=Path,required=True)
    ap.add_argument("--out",type=Path,required=True)
    ap.add_argument("--godot",type=Path,required=True)
    ap.add_argument("--workers",type=int,default=8,choices=range(1,33))
    ap.add_argument("--shard",default="0/1")
    ap.add_argument("--aggregate",action="store_true")
    ap.set_defaults(smoke=False,case=None)
    args=ap.parse_args()
    args.game=args.game.resolve()
    args.godot=args.godot.resolve()
    args.out=args.out.resolve()
    args.out.mkdir(exist_ok=True,parents=True)
    manifest=fingerprint(args.game,args.godot)
    spec=args.out/"cases.json"
    planned=b.canonical({"source":manifest,"inputs":dict(enumerate(b.GRID))})
    if spec.exists() and spec.read_text()!=planned:
        raise ValueError("Changed source or grid. Use a new directory")
    if not spec.exists():
        spec.write_text(planned)
    cases=set(b.select(args))
    paths={i:args.out/f"{i:04d}.json" for i in range(len(b.GRID))}
    rows={}
    for path in args.out.glob("*.json"):
        if path==spec:
            continue
        k=int(path.stem)
        if path!=paths.get(k) or k in rows:
            raise ValueError(f"Unexpected or duplicate case {path}")
        if k not in cases:
            continue
        try:
            row=json.loads(path.read_text())
            validate(row,k,manifest)
        except (ValueError,TypeError,KeyError,IndexError):
            if args.aggregate:
                raise
            path.rename(path.with_suffix(f".invalid-{time.time_ns()}"))
            continue
        rows[k]=row
    if not args.aggregate:
        with ThreadPoolExecutor(args.workers) as pool:
            pending=[pool.submit(attempt,i,args,manifest) for i in sorted(cases-set(rows))]
            for job in as_completed(pending):
                try:
                    row=job.result()
                except Exception as exc:
                    print("FAILED",exc,flush=True)
                    continue
                k=row["case"]
                tmp=paths[k].with_suffix(".part")
                tmp.write_text(b.canonical(row))
                tmp.replace(paths[k])
                rows[k]=row
                print(len(rows),k,row["outcome"],row["ticks"],row["cameraKills"],row["wallSeconds"],flush=True)
    if set(rows)!=cases or args.aggregate and len(rows)!=len(b.GRID):
        raise ValueError(f"Grid incomplete. {len(rows)} verified, {len(cases-set(rows))} missing in shard")
    if args.aggregate:
        (args.out/"attempts.jsonl").write_text("".join(b.canonical(rows[i])+"\n" for i in sorted(rows)))
    print(b.canonical(dict(count=len(rows),digest=b.digest_rows(rows.values()),byPolicy=b.report(rows.values()))))

if __name__=="__main__":
    main()
