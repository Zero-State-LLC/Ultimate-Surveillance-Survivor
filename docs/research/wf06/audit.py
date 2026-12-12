"""Read-only. Supply merged source, runtime, specs and masters ZIP. Optional two older witnesses."""
from collections import Counter
from hashlib import sha256
from pathlib import Path
from struct import unpack_from
from zipfile import ZipFile
import json
import sys

src, rt, specs, archive = (Path(p).resolve(strict=True) for p in sys.argv[1:5])
art, audio = src/"sources/art", src/"sources/sound"
index = rt/"Sources/SurveillanceCore/Resources/contracts/asset-catalog-001.json"
out = {}


def read(path):
    return json.loads(path.read_bytes())


def sha(path):
    return sha256(path.read_bytes()).hexdigest()


def check(ok, why):
    if not ok:
        raise ValueError(why)


def verify(path, expected):
    check(sha(path) == expected, path.name)


def digest(rows):
    return sha256(json.dumps(rows, sort_keys=True, separators=(",", ":")).encode()).hexdigest()


with ZipFile(archive) as z:
    manifest = json.loads(z.read("art-manifest.json"))
    check(len(manifest) == 2408 and len(z.namelist()) == 2409 and
          set(z.namelist()) == set(manifest) | {"art-manifest.json"}, "archive members")
    for key, expected in manifest.items():
        repo, name = key.split("/", 1)
        base = {"SS-runtime": rt, "SS-specs": specs}[repo]
        path = (base/name).resolve()
        check(path.is_relative_to(base), key)
        data = z.read(key)
        check(not data.startswith(b"version https://git-lfs.github.com/spec/v1"), key)
        check(sha256(data).hexdigest() == expected, key)
        verify(path, expected)
    out["archive"] = {"sha256": sha(archive), "members": len(manifest),
                      "art-manifest.json": sha256(z.read("art-manifest.json")).hexdigest()}
for prefix, base in [("runtime", rt), ("specs", specs)]:
    check((base/"LICENSE").read_text("utf8") ==
          (src/f"licenses/Zero-State-{prefix}.txt").read_text("utf8"), prefix)
out["masters"] = {n: h for n, h in manifest.items() if n.endswith(".blend")}
for key in [n for n in manifest if n.endswith("/provenance.json")]:
    record = read(rt/key.split("/", 1)[1])
    items = [(record, ["sourceMaster", "turnaroundReference", "meshyCandidateGlb"])]
    if "meshyHeroProps" in record:
        items = [(v, ["glb", "concept"]) for v in record["meshyHeroProps"].values()]
    for item, keys in items:
        for stem in keys:
            name = "SS-runtime/" + item[stem + "File"]
            check(manifest[name] == item[stem + "Sha256"], name)
for path in sorted(art.glob("*.blend")):
    check(path.read_bytes().startswith(b"\x28\xb5\x2f\xfd"), path.name)
    out["masters"]["SS-godot/sources/art/" + path.name] = sha(path)
check(len(out["masters"]) == 13, "master count")
out["glb"] = sum(k.endswith(".glb") for k in manifest)
arena = json.loads((src/"game/sim/profile.gd").read_text("utf8").split("const ARENA = ")[1])
layout = json.loads((src/"game/art/catalog.gd").read_text("utf8").split(
    "const LAYOUT = ")[1].split("const PAGES")[0])
solids = arena["permanentSolids"]
check(len(solids) == 14, "expected 14 permanent solids")
for solid, row in zip(solids, layout[:14], strict=True):
    check(row[0] == "env_" + solid["id"].replace("-", "_") and
          row[1:3] == [solid["center"][c] for c in "xy"] and
          row[5:] == [solid["halfSize"][c] for c in "xy"], solid["id"])
out["registered_solids"] = len(solids)

entries = read(index)["entries"]
out["catalog"] = {"sha256": sha(index), "decisions": Counter(v["admissionDecision"] for v in entries)}
sprites = {v["record"]["assetId"]: v["record"]["sha256"] for v in entries
           if v["admissionDecision"] == "originalAccepted" and v["record"]["kind"] == "sprite"}
check(sprites == read(art/"inputs.json") == {Path(k).stem: h for k, h in manifest.items()
                                             if k.startswith("SS-runtime/App/")}, "sprite registry")
signal = read(art/"Signal-provenance.json")
for group, root in [("runtime", rt), ("sources", art), ("textures", src/"game/art")]:
    for name, entry in signal[group].items():
        verify(root/name, entry["sha256"] if group == "textures" else entry)
out["art"] = {"sprites": len(sprites), "signal": {k: len(signal[k]) for k in ("runtime","sources","textures")}}

accepted = read(audio/"accepted/catalog.json")
check(all(v in entries and v["record"]["assetId"] == k for k, v in accepted.items()), "audio subset")
matches = sum(sha(audio/"accepted"/v["record"]["runtimePath"]) == v["record"]["sha256"]
              for v in accepted.values())
old, new = read(audio/"cue-map.json"), read(audio/"signal-edits.json")
check(old.keys().isdisjoint(new), "cue collision")
inputs = set()
for cue in old.values():
    for name, h in cue["sources"].items():
        verify(audio/name, h)
        inputs.add(name)
receipts = {cue["master"] for cue in new.values()}
for name in receipts:
    verify(audio/name, read((audio/name).with_suffix(".json"))["sha256"])
masters = {path.name for path in audio.glob("*.master")}
check(masters == receipts | {n for n in inputs if n.endswith(".master")}, "sound inputs")
for name in masters:
    check(read((audio/name).with_suffix(".json"))["id"], name)
out["audio"] = {"subset": len(accepted), "historical_hash_matches": matches,
                "contributing_inputs": len(inputs), "masters": len(masters),
                "receipt_hashes_checked": len(receipts), "legacy": len(old), "signal": len(new),
                "procedural": sorted(k for k, v in old.items() if not v["sources"])}

files = {f.relative_to(src/"game").as_posix(): sha(f) for f in (src/"game").rglob("*")
         if ".godot" not in f.parts and f.suffix in (".wav", ".jpg", ".png", ".ttf")}
first = {name: v[0] for name, v in read(src/"evidence/edition-assets.json")["sourceFiles"].items()}
out["game"] = {"counts": Counter(Path(n).suffix for n in files), "index_sha256": digest(files),
               "missing_first": len(files.keys() - first.keys()),
               "changed_first": sum(files[n] != first[n] for n in files.keys() & first.keys())}
current = first | {"art/"+n: row["sha256"] for n, row in signal["textures"].items()}
current.update({"audio/"+n+".wav": row["sha256"] for n, row in (old | new).items()})
check(len(files) == 110 and all(h == current[n] for n, h in files.items()), "merged edition index")
if len(sys.argv) > 5:
    prior, source_zip = (Path(p).resolve(strict=True) for p in sys.argv[5:])
    paths = [src/"game"/n for n in files] + list(art.glob("*.blend"))
    with ZipFile(source_zip) as oldzip:
        for f in paths:
            name = f.relative_to(src)
            check(f.read_bytes() == (prior/name).read_bytes() ==
                  oldzip.read("SS-godot/" + name.as_posix()), str(name))
    print(f"{len(paths)} matched per witness, ZIP SHA-256 {sha(source_zip)}", file=sys.stderr)


def font_names(data):
    # Windows English copyright, version and license in the OpenType name table.
    for i in range(unpack_from(">H", data, 4)[0]):
        tag, _, offset, _ = unpack_from(">4sIII", data, 12+i*16)
        if tag == b"name":
            _, count, start = unpack_from(">HHH", data, offset)
            for j in range(count):
                p, _, lang, kind, size, pos = unpack_from(">6H", data, offset+6+j*12)
                if p == 3 and lang == 1033 and kind in (0, 5, 13):
                    at = offset + start + pos
                    yield kind, data[at:at+size].decode("utf-16-be")


out["optional_fonts"] = {}
for path in sorted((src/"game/ui").glob("*.ttf")):
    names = dict(font_names(path.read_bytes()))
    notice = src/"licenses"/(path.stem.split("-")[0].lower()+"-OFL.txt")
    check("SIL Open Font License, Version 1.1" in names[13], path.name)
    check("SIL OPEN FONT LICENSE Version 1.1" in notice.read_text("utf8"), notice.name)
    out["optional_fonts"][path.name] = [names[0], names[5], sha(path), notice.name, sha(notice)]
out["pins"] = {p.relative_to(src).as_posix(): sha(p) for p in (
    art/"inputs.json", art/"Signal-provenance.json", audio/"signal-edits.json", audio/"cue-map.json",
    audio/"accepted/catalog.json", src/"evidence/edition-assets.json", *sorted((src/"licenses").glob("Godot-*")))}
print(json.dumps(out, indent=2, sort_keys=True))
