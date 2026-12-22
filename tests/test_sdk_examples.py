"""P6 · SDK-A01–04, A06, A11–12. Offline checks of the creator example sources and gate helpers.

The engine remains the admission authority. These tests only cover what a creator
commits (project JSON and a procedural part script) and the Python helpers that
build, tamper with and compare the exported kits.
"""
import hashlib
import importlib.util
import json
import os
import re
import struct
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from scripts.sdk import creator  # noqa: E402

_spec = importlib.util.spec_from_file_location("sdk_contract_schemas", ROOT / "tests/sdk/test_schemas.py")
schemas = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(schemas)

FIXTURES = schemas.EXAMPLES
SOCKETS = {"head": [(-220, 220), (0, 420), (-270, 220)], "chest": [(-225, 225), (-200, 240), (-230, 310)],
           "upper_arm_L": [(-145, 120), (-270, 95), (-140, 140)], "upper_arm_R": [(-120, 145), (-270, 95), (-140, 140)]}


def stock_strings():
    """Every quoted literal in the stock city and template modules."""
    found = set()
    for rel in ("game/sdk_city.gd", "game/world_source.gd", "sdk/shared/sdk_kit.gd", "sdk/shared/sdk_actor.gd"):
        found.update(re.findall(r'"([^"\n]+)"', (ROOT / rel).read_text(encoding="utf8")))
    return found


def placement(city):
    return [{k: v for k, v in d.items() if k not in ("name", "facade")} for d in city["districts"]]


def parse_glb(data):
    magic, version, length = struct.unpack_from("<III", data, 0)
    assert (magic, version, length) == (0x46546C67, 2, len(data))
    meta, kind = struct.unpack_from("<II", data, 12)
    assert kind == 0x4E4F534A and meta % 4 == 0 and meta <= 16384
    doc = json.loads(data[20:20 + meta])
    blen, bkind = struct.unpack_from("<II", data, 20 + meta)
    assert bkind == 0x004E4942 and blen % 4 == 0 and 28 + meta + blen == len(data)
    binary = data[28 + meta:]
    prim = doc["meshes"][0]["primitives"][0]
    pa, ia = doc["accessors"][prim["attributes"]["POSITION"]], doc["accessors"][prim["indices"]]
    pv, iv = doc["bufferViews"][pa["bufferView"]], doc["bufferViews"][ia["bufferView"]]
    floats = struct.unpack_from("<%df" % (pa["count"] * 3), binary, pv.get("byteOffset", 0))
    fmt = "H" if ia["componentType"] == 5123 else "I"
    indices = struct.unpack_from("<%d%s" % (ia["count"], fmt), binary, iv.get("byteOffset", 0))
    return doc, floats, list(indices)


class ExampleSources(unittest.TestCase):
    def test_sources_are_complete_schema_valid_projects(self):
        for name, path in creator.SOURCES.items():
            with self.subTest(example=name):
                project = json.loads((ROOT / path).read_bytes())
                self.assertTrue(schemas.accepts("project", project), path)
                self.assertEqual(project["manifest"]["license"], "original")
                self.assertFalse(project["manifest"]["source"].startswith("Creator Studio "))
                self.assertFalse(project["manifest"]["id"].startswith(("local.harbor.", "uss.")))

    def test_city_is_authored_rather_than_a_template(self):
        city = json.loads((ROOT / creator.SOURCES["city"]).read_bytes())
        harbor = FIXTURES["harbor"]["project"]
        names = [d["name"] for d in city["declaration"]["districts"]]
        self.assertEqual(len({n.strip().lower() for n in names}), 7)
        self.assertFalse(set(names) & stock_strings(), "district names reuse stock template text")
        self.assertNotEqual(city["manifest"]["name"], harbor["manifest"]["name"])
        self.assertNotIn(city["manifest"]["name"], stock_strings())
        ours, stock = placement(city["declaration"]), placement(harbor["declaration"])
        changed = [i for i in range(7) if ours[i] != stock[i]]
        self.assertGreaterEqual(len(changed), 4, "layout values must differ from the starter in most districts")
        # Every template places the authority court and extraction on or east of x=1, z>=0.
        self.assertLess(ours[5]["z"], 0)
        self.assertLess(ours[6]["z"], 0)

    def test_courier_has_its_own_parameters_and_part_recipe(self):
        courier = json.loads((ROOT / creator.SOURCES["courier"]).read_bytes())
        stock = FIXTURES["player"]["project"]
        decl = courier["declaration"]
        self.assertEqual(decl["role"], "player")
        self.assertNotEqual((decl["palette"], decl["shape"]), (stock["declaration"]["palette"], stock["declaration"]["shape"]))
        self.assertEqual(decl["parts"], [], "the source leaves cooking to Creator Studio")
        self.assertNotEqual(creator.PART["socket"], "head", "the stock example already wears a head part")
        self.assertNotIn(courier["manifest"]["name"], stock_strings())


class ProceduralPart(unittest.TestCase):
    def build(self, folder):
        out = Path(folder) / "part.glb"
        subprocess.run([sys.executable, "-B", str(ROOT / creator.PART["script"]), str(out)], check=True,
                       capture_output=True, timeout=60)
        return out.read_bytes()

    def test_generator_is_repeatable_and_fits_the_studio_subset(self):
        with tempfile.TemporaryDirectory() as a, tempfile.TemporaryDirectory() as b:
            first, second = self.build(a), self.build(b)
        self.assertEqual(first, second)
        self.assertLessEqual(len(first), 262144)
        doc, floats, indices = parse_glb(first)
        self.assertEqual(set(doc), {"asset", "scene", "scenes", "nodes", "meshes", "accessors", "bufferViews", "buffers"})
        self.assertEqual(doc["asset"]["version"], "2.0")
        self.assertEqual(len(doc["nodes"]), 1)
        self.assertNotIn("matrix", doc["nodes"][0])
        points = [tuple(round(v * 1000) for v in floats[i:i + 3]) for i in range(0, len(floats), 3)]
        self.assertLessEqual(len(points), 384)
        self.assertLessEqual(len(indices) // 3, 128)
        self.assertEqual(len(indices) % 3, 0)
        self.assertEqual(sorted(set(indices)), list(range(len(points))), "every point is used")
        bounds = SOCKETS[creator.PART["socket"]]
        for p in points:
            for axis in range(3):
                self.assertTrue(bounds[axis][0] <= p[axis] <= bounds[axis][1], (p, creator.PART["socket"]))
        accessor = doc["accessors"][doc["meshes"][0]["primitives"][0]["attributes"]["POSITION"]]
        for axis in range(3):
            column = floats[axis::3]
            self.assertAlmostEqual(accessor["min"][axis], min(column), delta=1e-6)
            self.assertAlmostEqual(accessor["max"][axis], max(column), delta=1e-6)
        centre = [sum(p[a] for p in points) / len(points) for a in range(3)]
        for i in range(0, len(indices), 3):
            a, b, c = (points[n] for n in indices[i:i + 3])
            u = [b[k] - a[k] for k in range(3)]
            v = [c[k] - a[k] for k in range(3)]
            n = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]]
            self.assertGreaterEqual(sum(x * x for x in n), 1, "zero-area triangle after millimetre rounding")
            out = [(a[k] + b[k] + c[k]) / 3 - centre[k] for k in range(3)]
            self.assertGreater(sum(n[k] * out[k] for k in range(3)), 0, "front faces use outward CCW winding")


def kit(project):
    return {"project": project, "sha256": schemas.sha(project)}


class GateHelpers(unittest.TestCase):
    def test_tamper_keeps_the_envelope_but_breaks_the_digest(self):
        original = schemas.canonical(kit(FIXTURES["harbor"]["project"]))
        changed = creator.tamper(original)
        self.assertNotEqual(changed, original)
        data = json.loads(changed)
        self.assertEqual(schemas.canonical(data), changed, "still canonical, so only the digest can reject it")
        self.assertEqual(data["sha256"], FIXTURES["harbor"]["sha256"])
        self.assertNotEqual(schemas.sha(data["project"]), data["sha256"])

    def test_sdk_result_reads_the_final_cli_line(self):
        log = 'Godot Engine\nUSS_SDK {"ok":true,"sha256":"%s","slot":"city"}\n' % ("a" * 64)
        self.assertEqual(creator.sdk_result(log)["slot"], "city")
        with self.assertRaises(ValueError):
            creator.sdk_result("no result here")

    def test_build_comparison_requires_repeatable_digests_distinct_from_templates(self):
        a = {"Lantern.usskit": {"file": "1" * 64, "sha256": "2" * 64}}
        self.assertEqual(creator.compare_builds(a, json.loads(json.dumps(a)), {"3" * 64}), [])
        drift = {"Lantern.usskit": {"file": "4" * 64, "sha256": "2" * 64}}
        self.assertTrue(creator.compare_builds(a, drift, set()))
        self.assertTrue(creator.compare_builds(a, a, {"2" * 64}))
        self.assertTrue(creator.compare_builds(a, a, {"1" * 64}))
        self.assertTrue(creator.compare_builds({}, {}, set()))

    def test_loaded_evidence_must_name_the_example_districts_and_part(self):
        names = ["A", "B", "C", "D", "E", "F", "G"]
        look = ["slate", "guard", "chest"]
        part = "f" * 64
        good = "\n".join([
            "LOADED city " + json.dumps(names, separators=(",", ":")),
            "LOADED streets 7",
            "LOADED courier slate guard chest %s triangles 48 of 48" % part,
            "EXTRACTED 4000 %s %s" % ("d" * 64, "e" * 64),
            "REJECTED checksum checksum  \u00b7  sha256  \u00b7  This package has changed.",
            "PASS SDK native examples",
        ])

        def problems(log, look=look, part=part, oracle="d" * 64):
            return creator.loaded_problems(log, names, look, part, 48, oracle)

        self.assertEqual(problems(good), [])
        self.assertTrue(problems(good.replace('"G"', '"Lantern Pier"')))
        self.assertTrue(problems(good, part="0" * 64))
        self.assertTrue(problems(good.replace("48 of 48", "0 of 48")))
        self.assertTrue(problems(good, oracle="c" * 64))
        self.assertTrue(problems(good, look=["moss", "guard", "chest"]))
        self.assertTrue(problems(good.replace("slate guard chest", "slate standard chest")))
        self.assertTrue(problems(good.replace("slate guard chest", "slate guard head")))
        self.assertTrue(problems(good.replace("REJECTED checksum checksum", "REJECTED checksumless checksum")))
        self.assertTrue(problems(good.replace("REJECTED checksum checksum", "REJECTED canonical checksum")))

    def test_cli_rows_keep_the_exit_code_when_studio_prints_no_result(self):
        result = 'USS_SDK {"ok":true,"sha256":"%s"}\n' % ("a" * 64)
        rejected = 'USS_SDK {"ok":false,"error":{"code":"checksum"}}\n'
        with tempfile.TemporaryDirectory() as folder:
            out = Path(folder)
            with self.assertRaisesRegex(ValueError, "exit 3"):
                creator.check_result(out, "pack", ["pack", "a.json"], 3, "Godot crashed\n")
            self.assertEqual(creator.check_result(out, "validate", ["validate", "a.json"], 0, result)["ok"], True)
            self.assertEqual(creator.check_result(out, "bad", ["validate", "b.usskit"], 2, rejected, expect=2)["ok"], False)
            with self.assertRaises(ValueError):
                creator.check_result(out, "noisy", [], 0, "ERROR: boom\n" + result)
            with self.assertRaises(ValueError):
                creator.check_result(out, "accepted", [], 0, result, expect=2)
            rows = [json.loads(x) for x in (out / "cli.jsonl").read_text(encoding="utf8").splitlines()]
        self.assertEqual(rows[0], {"label": "pack", "options": ["pack", "a.json"], "exit": 3, "result": None})
        self.assertEqual([r["label"] for r in rows], ["pack", "validate", "bad", "noisy", "accepted"])


class NativeEnvironment(unittest.TestCase):
    def test_only_examples_mode_sees_a_kit_folder(self):
        with tempfile.TemporaryDirectory() as folder, mock.patch.dict(os.environ, {"USS_SDK_REVIEW_KITS": folder}):
            home = Path(folder)
            kits = home / "kits"
            kits.mkdir()
            (kits / "Lantern Locks.usskit").write_bytes(b"{}")
            for purpose in ("proof", "cards", "bench", "soak", "sample"):
                env = creator.review_environment(home / purpose, purpose)
                self.assertNotIn("USS_SDK_REVIEW_KITS", env, purpose)
                self.assertEqual(env["USS_SDK_REVIEW"], "disposable-001")
                self.assertEqual(env["APPDATA"], str(home / purpose))
            env = creator.review_environment(home / "examples", "examples", kits)
            self.assertEqual(env["USS_SDK_REVIEW_KITS"], str(kits))
            for missing in (None, home / "missing", home / "proof"):
                with self.assertRaises(ValueError):
                    creator.review_environment(home / "again", "examples", missing)


class GateConsole(unittest.TestCase):
    def test_the_final_line_survives_a_legacy_console(self):
        code = "from scripts import verify_sdk as g; g.console(); print('FAIL SDK verify cli \\u2212 \\u6e2f')"
        env = dict(os.environ, PYTHONIOENCODING="cp1252", PYTHONUTF8="0")
        p = subprocess.run([sys.executable, "-B", "-c", code], cwd=ROOT, env=env, capture_output=True, timeout=60)
        self.assertEqual(p.returncode, 0, p.stderr.decode(errors="replace"))
        self.assertIn(b"FAIL SDK verify cli \\u2212 \\u6e2f", p.stdout)


if __name__ == "__main__":
    unittest.main()
