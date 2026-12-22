"""Reconcile the private Windows allowlist and verify a clean offline extraction."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import shutil
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))
from scripts import audit_package, verify_build as v
from scripts.sdk.guide import write_guide

ARCHIVE = "USS-Creator-SDK-Windows-x64.zip"
ART = ["Breakwater.blend","Breakwater.glb","roundtrip.json","harbor_cap.py"]
DOCS = ["characters.md","operations.md","studio.md"]
KITS = ["Breakwater Courier","Harbor Magistrate","Rain Harbor","Tide Vendor"]
DRAFTS = KITS + ["East Basin","Slate Junction"]
APPS = {"game":"CivicPulse","studio":"CreatorStudio"}
SCHEMAS = "character city diagnostic kit lock manifest pin project run".split()
INTRO = ["Godot-notices.json","Start Here.html","Provenance.json","SHA256SUMS.txt"]
PAYLOAD = (["Godot-notices.json"] + [name+ext for name in APPS.values() for ext in [".exe",".pck"]]
           + ["Kits/"+name+".usskit" for name in KITS] + ["Templates/"+name+".json" for name in DRAFTS])
ALLOWED = sorted(PAYLOAD + INTRO[1:] + ["Blender/"+s for s in ART] + ["Manual/"+s for s in DOCS]
                 + ["Schemas/"+s+".schema.json" for s in SCHEMAS])
BASE = "b60d198f8c51e2ad16599a15e87cdcbc0f0ace9d"


def copy(path, dest):
    if not path.is_file() or path.resolve()!=path or path.stat().st_nlink!=1:
        raise ValueError("Expected a regular source file "+str(path))
    dest.parent.mkdir(parents=True,exist_ok=True)
    shutil.copyfile(path,dest)
    v.verify(dest,v.digest(path))


def checksums(root):
    return "".join(f"{v.digest(root/key)}  {key}\n" for key in ALLOWED if key!="SHA256SUMS.txt").encode()


def inspect(root):
    if sorted(p.relative_to(root).as_posix() for p in root.rglob("*") if p.is_file()) != ALLOWED:
        raise ValueError("Unexpected package inventory")
    if (root/"SHA256SUMS.txt").read_bytes()!=checksums(root):
        raise ValueError("Manifest drift")
    for app in APPS.values():
        v.verify(root/(app+".exe"),v.ENGINE["binaries_sha256"]["windows_release_x86_64.exe"])
    notices=audit_package.audit_notices((root/"Godot-notices.json").read_bytes())
    if not notices["ok"]:
        raise ValueError(notices["findings"])
    for name in KITS:
        payload=(root/"Kits"/(name+".usskit")).read_bytes()
        draft=(root/"Templates"/(name+".json")).read_bytes()
        if len(payload)>262144 or payload!=b'{"project":'+draft+b',"sha256":"'+sha256(draft).hexdigest().encode()+b'"}':
            raise ValueError("Draft and kit disagree for "+name)
        m=json.loads(draft)["manifest"]
        if m["scope"]!="private" or m["license"]!="original" or m["author"]!="USS Creator SDK":
            raise ValueError("Unexpected starter credit")
    art=root/"Blender"
    info=json.loads((art/"roundtrip.json").read_bytes())
    for src,k in zip([ART[0],ART[1],ART[3]],["native","glb","helper"]):
        v.verify(art/src,info[k+"_sha256"])
    player=json.loads((root/"Templates/Breakwater Courier.json").read_bytes())
    if player["declaration"]["parts"][0]["sha256"]!=info["glb_sha256"]:
        raise ValueError("Wrong source mesh")
    print("Verified",len(ALLOWED),"files,",notices["component_count"],"notice components,",len(KITS),"exact kits")


def build(source, art, out):
    folder=out/"Windows"
    folder.mkdir(parents=True)
    for key in PAYLOAD:
        copy(source/"Windows"/key,folder/key)
    audits={}
    for key,name in APPS.items():
        record=json.loads((source/key/"build.json").read_bytes())
        audit=json.loads((source/key/"audit.json").read_bytes())
        if (audit["failures"] or record["music"]!="omitted" or "lab/encounter/score.gd" in record["sources"]
                or record["editor"]!=v.ENGINE["version"]):
            raise ValueError("Unexpected build inputs")
        for ext in ("exe","pck"):
            v.verify(folder/(name+"."+ext),record["pack" if ext=="pck" else "exe"])
        audits[name]={"sha256":record["pack"],"entries":audit["entry_count"],"inputs":record["staged"]}
    for name in DOCS:
        (folder/"Manual").mkdir(exist_ok=True)
        (folder/"Manual"/name).write_bytes((ROOT/"docs/sdk"/name).read_bytes().replace(b"\r\n",b"\n"))
    for key in SCHEMAS:
        name=key+".schema.json"
        (folder/"Schemas").mkdir(exist_ok=True)
        (folder/"Schemas"/name).write_bytes((ROOT/"contracts/sdk"/name).read_bytes().replace(b"\r\n",b"\n"))
    for name in ART:
        src=ROOT/"sdk/blender" if name.endswith(".py") else art
        copy(src/name,folder/"Blender"/name)
    origins={
        "engine":{"version":v.ENGINE["version"],"source":"Godot official Windows x86_64 release template",
                  "license":"MIT and bundled components. See Godot-notices.json.","sha256":v.digest(folder/"CivicPulse.exe")},
        "scope":"Private engineering only. No distribution license or rights grant.",
        "project":"Zero State LLC / Ultimate Surveillance Survivor / Creator SDK 0.1",
        "base":BASE, "game_and_studio":audits, "audio":"Gameplay effects and captions. Music omitted.",
        "project_license":"NOASSERTION. Owner clearance pending.",
        "samples":"Original code-authored fictional templates by Codex for Zero State LLC. No external media imports.",
        "recipes":["scripts/sdk/build.py","sdk/shared/sdk_kit.gd","scripts/sdk/examples.gd","Blender/harbor_cap.py","scripts/sdk/package.py"],
        "sample_proof":json.loads((folder/"Blender/roundtrip.json").read_bytes()),
        "inventory":"SHA256SUMS.txt covers all other files, including this record."}
    (folder/"Provenance.json").write_bytes((json.dumps(origins,indent=2,sort_keys=True)+"\n").encode())
    write_guide(folder)
    (folder/"SHA256SUMS.txt").write_bytes(checksums(folder))
    inspect(folder)
    with zipfile.ZipFile(out/ARCHIVE,"x") as archive:
        for key in ALLOWED:
            item=zipfile.ZipInfo("Windows/"+key,(2026,12,16,0,0,0))
            item.create_system=0
            item.external_attr=32
            archive.writestr(item,(folder/key).read_bytes(),compress_type=zipfile.ZIP_DEFLATED,compresslevel=6)
    print("Archive",v.digest(out/ARCHIVE))


def extract(archive_path, out):
    # This checker is for this exact operator-produced release layout only.
    with zipfile.ZipFile(archive_path) as archive:
        if archive.namelist()!=["Windows/"+key for key in ALLOWED] or sum(i.file_size for i in archive.infolist())>256*1024**2:
            raise ValueError("Unexpected release layout")
        out.mkdir(parents=True)
        for key in ALLOWED:
            path=out/"Windows"/key
            path.parent.mkdir(parents=True,exist_ok=True)
            with archive.open("Windows/"+key) as src, path.open("xb") as dest:
                shutil.copyfileobj(src,dest)
    inspect(out/"Windows")
    print("Archive",v.digest(archive_path))


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    operation=parser.add_mutually_exclusive_group(required=True)
    operation.add_argument("--build",type=Path)
    operation.add_argument("--check",type=Path)
    parser.add_argument("--art",type=Path)
    parser.add_argument("--out",type=Path,required=True)
    args=parser.parse_args()
    out=args.out.resolve()
    if out.exists() or out.is_relative_to(ROOT):
        parser.error("Use a fresh output directory outside the checkout.")
    if args.check:
        extract(args.check.resolve(),out)
    elif args.art:
        build(args.build.resolve(),args.art.resolve(),out)
    else:
        parser.error("--build needs --art pointing at the Blender sample directory")
