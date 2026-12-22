"""SDK-P1 / SDK-A01–03, A08, A12. Offline contract examples, never an admission path."""
import hashlib
import json
from pathlib import Path
import re
import sys
import unittest
from copy import deepcopy


HERE = Path(__file__).resolve().parent
SCHEMAS = HERE.parents[1] / "contracts" / "sdk"
EXAMPLES = json.loads((HERE / "sdk-001.fixtures.json").read_bytes())
FILES = {p.name: json.loads(p.read_bytes()) for p in SCHEMAS.glob("*.schema.json")}


def canonical(value):
    return json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode()


def sha(value):
    return hashlib.sha256(canonical(value)).hexdigest()


# Only keywords exercised by this offline fixture suite. Unknown keywords fail the test.
# Resolve references from the local schema set. No network, third-party imports or runtime use.
def matches(value, schema, file):
    supported = {
        "$schema", "$id", "title", "description", "$ref", "$defs", "type", "const",
        "enum", "pattern", "minLength", "maxLength", "minimum", "maximum", "oneOf",
        "properties", "additionalProperties", "required", "items", "minItems",
        "maxItems", "uniqueItems",
    }
    if unknown := schema.keys() - supported:
        raise ValueError(unknown)
    if "$ref" in schema:
        sibling, _, pointer = schema["$ref"].partition("#")
        target = FILES[sibling or file]
        for key in pointer.split("/")[1:]:
            target = target[key]
        if not matches(value, target, sibling or file):
            return False
    if "oneOf" in schema and sum(matches(value, s, file) for s in schema["oneOf"]) != 1:
        return False
    if "const" in schema and canonical(value) != canonical(schema["const"]):
        return False
    if "enum" in schema and not any(canonical(value) == canonical(v) for v in schema["enum"]):
        return False
    types = {"integer": int, "string": str, "object": dict, "array": list, "boolean": bool}
    if "type" in schema and type(value) is not types[schema["type"]]:
        return False
    if isinstance(value, dict):
        if set(schema.get("required", [])) - value.keys():
            return False
        fields = schema.get("properties", {})
        for name, child in value.items():
            rule = fields.get(name, schema.get("additionalProperties", {}))
            if rule is False or not matches(child, rule, file):
                return False
    if isinstance(value, list):
        if not schema.get("minItems", 0) <= len(value) <= schema.get("maxItems", len(value)):
            return False
        if schema.get("uniqueItems") and len(set(map(canonical, value))) != len(value):
            return False
        return all(matches(v, schema.get("items", {}), file) for v in value)
    if isinstance(value, str):
        if not schema.get("minLength", 0) <= len(value) <= schema.get("maxLength", len(value)):
            return False
        return re.search(schema.get("pattern", ""), value) is not None
    if type(value) is int:
        return schema.get("minimum", value) <= value <= schema.get("maximum", value)
    return True


def accepts(name, value):
    file = name + ".schema.json"
    return matches(value, FILES[file], file)


def samples():
    city = EXAMPLES["harbor"]["project"]
    run = EXAMPLES["summary"]
    return {
        "kit": EXAMPLES["harbor"], "project": city, "manifest": city["manifest"],
        "city": city["declaration"], "character": EXAMPLES["courier"]["project"]["declaration"],
        "pin": run["lock"]["packages"][0], "lock": run["lock"], "run": run,
        "diagnostic": EXAMPLES["diagnostic"],
    }


def invalid_examples():
    # Each mutation changes one field in a known example.
    for name, original in samples().items():
        for key in original:
            yield name, "missing " + key, {k: v for k, v in original.items() if k != key}
        yield name, "extra field", {**original, "unknown": 42}
    part = samples()["character"]["parts"][0]
    pin = samples()["pin"]
    for name, path, bad in [
        ("kit", "sha256", ["A"*64, "a"*63, "0"*64+"\n"]),
        ("project", "manifest.type", ["character"]),
        ("manifest", "name", ["", " Name", "Name ", "x"*41, "x\u202ey", "A\n"]),
        ("manifest", "source", ["w"*97]),
        ("manifest", "dependencies", [[pin, pin], [{**pin, "id": f"a.b{i}"} for i in range(4)]]),
        ("manifest", "scope", ["public"]), ("manifest", "license", ["unknown"]),
        ("manifest", "sdk", ["0.2"]), ("manifest", "rules", ["uss-rules-002"]),
        ("pin", "id", ["uss.x", "official.x", "builtin.x", "A.bc", "a.b\n", "a.b.c.d.e", "a"]),
        ("pin", "version", ["01.0.0", "1.0", "10000.0.0", "0.0.0\n", "1.0.0-rc1"]),
        ("lock", "compiler", ["unknown"]), ("lock", "packages", [[pin, pin]]),
        ("lock", "set", ["sha256"]), ("city", "layout", ["daily"]),
        ("city", "districts", [[], samples()["city"]["districts"][:6]]),
        ("city", "districts.0.name", ["   ", "x"*25]),
        ("city", "districts.0.x", [True, 1.25, "1", 5, -5]),
        ("city", "districts.0.height", [-1, 5]), ("city", "districts.0.cover", [-12, False]),
        ("city", "districts.0.spawn", [7]), ("city", "districts.0.camera", [-11]),
        ("city", "districts.0.relay", [8]), ("city", "districts.0.facade", ["concrete"]),
        ("character", "role", ["boss"]), ("character", "binding", ["victorianVendor"]),
        ("character", "rig", ["moderate-1"]), ("character", "parts", [[part, part]]),
        ("character", "parts.0.bone", ["neck"]), ("character", "parts.0.vertices", [[0]*8, [0]*1153]),
        ("character", "parts.0.indices", [[0, 1], [0, 1, 384], [0]*385]),
        ("character", "parts.0.sha256", ["not-a-hash"]),
        ("diagnostic", "ok", [True, 0]), ("diagnostic", "error.severity", ["warning"]),
        ("diagnostic", "error.message", ["", None]), ("run", "schema", ["uss-receipt-001"]),
        ("run", "receipt.identity.mode", ["daily"]), ("run", "receipt.identity.seed", ["01", 5]),
        ("run", "receipt.identity.arenaVersion", ["uss-civic-seam-001"]),
        ("run", "receipt.durationTicks", [0, 216001]), ("run", "receipt.cameras.blackout", [0]),
        ("run", "receipt.stateDigest", ["x"*64]), ("run", "receipt.outcome", ["win"]),
        ("run", "tape", ["UT2", "UT1:"+"a"*64+":123", "UT1:"+"a"*64+":ABCDEF"]),
    ]:
        for value in bad:
            candidate = deepcopy(samples()[name])
            target = candidate
            *keys, field = path.split(".")
            for key in keys:
                target = target[int(key)] if isinstance(target, list) else target[key]
            target[field] = value
            yield name, path, candidate
    for role in ["enemy", "boss"]:
        yield "character", role + " part", {**EXAMPLES[role]["project"]["declaration"], "parts": [part]}
    for key, field, value in [
        ("diagnostic", "error", {"code": "missing", "path": "manifest", "message": "Missing field"}),
        ("character", "parts", [{**part, "material": "unsupported"}]),
        ("city", "districts", [{**d, "extra": 0} for d in samples()["city"]["districts"]]),
    ]:
        yield key, field, {**samples()[key], field: value}


class Contracts(unittest.TestCase):
    def test_examples(self):
        for name, value in samples().items():
            with self.subTest(name=name):
                self.assertTrue(accepts(name, value))
        for key in ["harbor", "player", "enemy", "boss", "pair", "courier"]:
            with self.subTest(example=key):
                kit = EXAMPLES[key]
                self.assertTrue(accepts("kit", kit))
                self.assertEqual(sha(kit["project"]), kit["sha256"])
        dependency = EXAMPLES["pair"]["project"]["manifest"]["dependencies"][0]
        self.assertEqual(dependency["sha256"], EXAMPLES["player"]["sha256"])
        lock = EXAMPLES["summary"]["lock"]
        self.assertEqual(sha(lock["packages"]), lock["set"])
        self.assertEqual(lock["packages"][0]["sha256"], EXAMPLES["harbor"]["sha256"])

    def test_world_and_presentation_hashes(self):
        city = samples()["city"]
        lock = samples()["lock"]
        pads = [{k: v for k, v in d.items() if k not in ("name", "facade")} for d in city["districts"]]
        labels = [[d["name"], d["facade"]] for d in city["districts"]]
        self.assertEqual(sha([lock["rules"], lock["game"], {"districts": pads}]), lock["authority"])
        self.assertEqual(sha({"city": {"theme": city["theme"], "districts": labels}}), lock["presentation"])

    def test_boundaries(self):
        pin = samples()["pin"]
        self.assertTrue(accepts("pin", {**pin, "id": ".".join(["z"*20]*4), "version": "9999.0.9999"}))
        self.assertTrue(accepts("manifest", {**samples()["manifest"], "source": "A"*96, "author": "港"*40}))
        # Shape only. This edited example cannot pass the engine's exact replay check.
        stock = deepcopy(samples()["run"])
        stock["lock"]["compiler"] = "uss-worldgen-001"
        stock["receipt"]["identity"].update(generatorVersion="uss-worldgen-001",
                                            arenaVersion="uss-civic-seam-001", mode="standard")
        self.assertTrue(accepts("run", stock))

    def test_rejections(self):
        for name, field, candidate in invalid_examples():
            with self.subTest(schema=name, field=field):
                self.assertFalse(accepts(name, candidate))

    def test_structural_limits(self):
        # Schema-valid declarations still need digests and geometry checked by the engine.
        self.assertTrue(accepts("kit", {**EXAMPLES["harbor"], "sha256": "0"*64}))
        overlap = deepcopy(samples()["city"])
        overlap["districts"][1]["z"] = overlap["districts"][0]["z"]
        self.assertTrue(accepts("city", overlap))


def observed(cli, profiles):
    """Compare CLI files and both staged replay outputs with the frozen fixture."""
    for filename, expected in [("harbor.json", samples()["project"]), ("city.usskit", samples()["kit"])]:
        if (cli / filename).read_bytes() != canonical(expected):
            raise ValueError(filename)
    outputs = []
    for target in ["source", "pack"]:
        package_dir = profiles / (target + "-packages") / "ultimate-encounter-test"
        studio_dir = profiles / (target + "-studio_journey") / "uss-creator-001"
        for key in ["harbor", "player", "enemy", "boss", "Pair", "Courier"]:
            path = (studio_dir if key in ["Pair", "Courier"] else package_dir) / (key + ".usskit")
            kit = path.read_bytes()
            if kit != canonical(EXAMPLES[key.lower()]) or not accepts("kit", json.loads(kit)):
                raise ValueError(path)
        folder = profiles / (target + "-replay") / "ultimate-encounter-test"
        data = (folder / "verified.json").read_bytes()
        run = json.loads(data)
        if not accepts("run", run) or {**run, "tape": ""} != EXAMPLES["summary"]:
            raise ValueError(target + " receipt or lock")
        _, digest, payload = run["tape"].split(":")
        if hashlib.sha256(payload.encode()).hexdigest() != digest:
            raise ValueError(target + " UT1 checksum")
        ticks = sum(code < 32 for code in bytes.fromhex(payload)[2::3])
        if ticks != run["receipt"]["durationTicks"]:
            raise ValueError(target + " UT1 duration")
        outputs.append(data)
        print(target, "six kits matched, ticks", ticks, "run SHA-256", hashlib.sha256(data).hexdigest())
    if outputs[0] != outputs[1]:
        raise ValueError("source and pack differ")


if __name__ == "__main__":
    if len(sys.argv) == 4 and sys.argv[1] == "--observed":
        observed(Path(sys.argv[2]), Path(sys.argv[3]))
    else:
        unittest.main()
