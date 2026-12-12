"""Check the U-03 matrix and committed fixture in a fresh verified U-01 shell build."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
from check_candidate_001 import CONTENT, words, bounded, check
from verify_build import Build, ENGINE, digest, verify


def wire(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":")).encode()


def inputs():
    raw = (ROOT / "contracts/gameplay-v3.json").read_bytes().replace(b"\r\n", b"\n")
    check(sha256(raw).hexdigest(), CONTENT)
    table = json.loads(raw)
    source = (ROOT / "game/world_source.gd").read_text(encoding="utf-8")
    def constant(name):
        return json.JSONDecoder().raw_decode(source.split(f"const {name} := ", 1)[1])[0]
    check(constant("CONTENT"), CONTENT)
    check(constant("TUNING"), dict(
        arenaVersion=table["identity"]["arena"], generatorVersion=table["identity"]["generator"],
        unit=table["simulation"]["position_units_per_m"], spawn=table["director"]["min_spawn_distance_m"],
        cameras=table["surveillance"]["designated_camera_range"], fanout=table["surveillance"]["alert_max_fanout"],
        hold=table["extraction"]["hold_ticks"]))
    plan = constant("PLAN")
    check(sha256(wire(plan)).hexdigest(), constant("SOURCE"))
    return plan, constant("SOURCE")


def audit(data, plan, source):
    cases = data.splitlines()
    check(len(cases), 300)
    rows = ["mode,seed,recipe_sha256,solids_sha256"]
    for i, line in enumerate(cases):
        mode = ("quick", "standard", "daily")[i // 100]
        seed = i % 100 if i % 100 < 99 else 2**64 - 1
        key, payload = line.split(b" ", 1)
        obj = json.loads(payload)
        check(wire(obj), payload)
        check(sha256(payload).hexdigest(), key.decode())
        check(obj["request"], dict(seed=str(seed), mode=mode, sourceDigest=source,
              contentDigest=CONTENT, arenaVersion="uss-civic-seam-001", generatorVersion="uss-worldgen-001"))
        stream = words(seed)
        for j, (_, x, y, z) in enumerate(plan["districts"]):
            column_x = plan["columns"][bounded(stream, 4)]
            spawn_x = plan["spawns"][bounded(stream, 2)]
            check(obj["solids"][3*j]["x0"], (x + column_x - 2)*256)
            check(obj["spawns"][j]["x"], (x + spawn_x)*256)
        chunks = obj["chunks"]
        check([(c["x"], c["z"]) for c in chunks], [(x,z) for x in (-1,0,1) for z in (-1,0)])
        for c in chunks:
            for kind in ("solids", "links", "surfaces"):
                expected = [p["id"] for p in obj[kind] if all(
                    p[axis+"0"] // 32768 <= c[axis] <= (p[axis+"1"] - 1) // 32768
                    for axis in ("x","z"))]
                check(c[kind], expected)
        rows.append(f'{mode},{seed},{key.decode()},{sha256(wire(obj["solids"])).hexdigest()}')
    return "\n".join(rows) + "\n"


def main(root):
    plan, source = inputs()
    pack = root / "Windows/Ultimate.pck"
    receipt = json.loads((root / "receipt.json").read_text(encoding="utf-8"))
    check(receipt["mode"], "shell")
    verify(pack, receipt["pack_sha256"])
    if sys.platform == "win32":
        editor = root / "engine" / ENGINE["windows"].removesuffix(".zip").replace(".exe", "_console.exe")
        for name, sha in ENGINE["binaries_sha256"].items():
            if name.startswith("Godot_"):
                verify(root / "engine" / name, sha)
    elif sys.platform == "linux":
        editor = root / "engine" / ENGINE["linux"].removesuffix(".zip")
    else:
        raise ValueError("Requires a U-01 Windows or Linux build")
    verify(editor, receipt["editor_sha256"])
    build = Build(root, editor)
    driver = Path(__file__).with_suffix(".gd")
    hashes = {}
    for file in sorted((ROOT / "game").glob("world*")):
        hashes[file.name] = digest(file)
        verify(build.game / file.name, hashes[file.name])
    targets = {}
    for target, args in (("source", ("--path", build.game)), ("pack", ("--main-pack", pack))):
        name = "world-" + target
        log = build.run(name, editor, "--headless", *args, "--script", driver, timeout=120)
        check(log.splitlines()[-1], "PASS world")
        data = (root / "profiles" / name / "ultimate-v3/recipes.jsonl").read_bytes()
        rows = audit(data, plan, source)
        targets[target] = dict(recipes=sha256(data).hexdigest(), log=digest(root / (name + ".log")))
    check(targets["source"]["recipes"], targets["pack"]["recipes"])
    expected = Path(__file__).with_name("evidence") / "world.csv"
    check(sha256(rows.encode()).hexdigest(), digest(expected))
    matrix = root / "world.csv"
    matrix.write_text(rows, encoding="utf-8", newline="\n")
    report = dict(targets=targets, matrix=digest(matrix), sources=hashes, plan=source, content=CONTENT,
                  engine=receipt["godot"], platform=receipt["platform"], pack=digest(pack),
                  driver=digest(driver), checker=digest(Path(__file__)))
    (root / "world.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8", newline="\n")
    print("PASS 300 recipes in source and Windows PCK", targets["pack"]["recipes"])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("build", type=Path)
    main(parser.parse_args().build.resolve())
