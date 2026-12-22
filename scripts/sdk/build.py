"""Stage independent private Windows projects and audit every exported resource."""
from pathlib import Path
import argparse, json, shutil, sys
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT))
from scripts import verify_encounter as encounter, audit_package
v=encounter.vb
STUDIO = ("studio","studio_document","studio_map","studio_stage","studio_ui","studio_starter")

def stage_studio(directory):
    sources={}
    directory.mkdir(parents=True)
    for rel in ("sdk/studio/project.godot","sdk/studio/studio.tscn","game/export_presets.cfg"):
        encounter.stage_module(directory,sources,rel)
    for module in STUDIO:
        encounter.stage_module(directory,sources,f"sdk/studio/{module}.gd")
    for name in ("world_source","world_recipe","world_rng","world_geometry","sdk_city"):
        for ext in [".gd",".gd.uid"]:
            encounter.stage_module(directory,sources,"game/"+name+ext)
    for name in ("horde_mesh.gd","vat.gd","vat.gdshader","impact.gd","moderate_view.gd"):
        for suffix in ["",".uid"]:
            encounter.stage_module(directory,sources,"lab/encounter/"+name+suffix)
    encounter.stage_sdk(directory,sources,studio=True)
    return sources

def stabilize(directory):
    encounter.assign_script_uids(directory)
    # Canonical newlines make a fresh checkout independent of core.autocrlf.
    for p in sorted(directory.iterdir()):
        if not p.is_file() or p.suffix not in (".gd",".gdshader",".cfg",".tscn",".godot",".uid"):
            raise ValueError("Unadmitted source "+p.name)
        p.write_bytes(p.read_bytes().replace(b"\r\n",b"\n"))

def tools(editor):
    version=v.inspect_interpreter()
    if editor.name!="Godot_v4.7.2-stable_win64_console.exe":
        raise ValueError("Use the pinned portable Windows console editor")
    for name,sha in v.ENGINE["binaries_sha256"].items():
        folder=editor.parent if name.startswith("Godot_") else editor.parent/"editor_data/export_templates"/v.ENGINE["templates"]
        v.verify(folder/name,sha)
    if not (editor.parent/"_sc_").is_file():
        raise ValueError("Expected an isolated portable editor")
    return version

def export(editor,out,studio):
    out.mkdir(parents=True)
    b=v.Build(out,editor)
    name="CreatorStudio" if studio else "CivicPulse"
    print(name,flush=True)
    if b.run("version",editor,"--version").strip()!=v.ENGINE["version"]:
        raise ValueError("Incorrect editor revision")
    if studio:
        src=stage_studio(b.game)
    else:
        src=encounter.stage(b.game,without_score=True)
    stabilize(b.game)
    staged={p.name:v.digest(p) for p in sorted(b.game.iterdir())}
    packed=b.export(name)
    for key,digest in src.items():v.verify(ROOT/key,digest)
    for key,digest in staged.items():v.verify(b.game/key,digest)
    failures=[]
    recipe={key:staged[encounter.staged_name(key)] for key in src}
    audit=audit_package._reconcile_pck(audit_package.parse_pck(packed.read_bytes()),recipe,failures,
                                      expected_engine_version=v.ENGINE["version"],studio=studio)
    (out/"audit.json").write_text(json.dumps({"failures":failures,**audit},indent=2))
    if failures:raise ValueError(failures[:6])
    manifest={"name":name,"editor":v.ENGINE["version"],"sources":src,"staged":staged,"pack":v.digest(packed),
              "exe":v.digest(packed.with_suffix(".exe")),"music":"omitted","pck_entries":audit["entry_count"]}
    (out/"build.json").write_text(json.dumps(manifest,sort_keys=True,indent=2)+"\n")
    return packed

def build(editor,out):
    if out.exists() or out.is_relative_to(ROOT):
        raise ValueError("Choose a fresh build directory outside the source checkout")
    info=tools(editor)
    print(info,flush=True)
    dist=out/"Windows"
    dist.mkdir(parents=True)
    for studio in (False,True):
        p=export(editor,out/("studio" if studio else "game"),studio)
        for f in [p,p.with_suffix(".exe")]:
            shutil.copyfile(f,dist/f.name)
            v.verify(dist/f.name,v.digest(f))
        print(p.stem,v.digest(p),flush=True)

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--editor",required=True,type=Path)
    parser.add_argument("--out",required=True,type=Path)
    args=parser.parse_args()
    build(args.editor.resolve(),args.out.resolve())
