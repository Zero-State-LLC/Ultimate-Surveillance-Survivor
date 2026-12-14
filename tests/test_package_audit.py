import hashlib
import json
from pathlib import Path
import struct
from tempfile import TemporaryDirectory
import unittest
import zipfile

from scripts import audit_package as audit
from scripts import private_desktop as desktop


def build_pck_v4(entries: dict[str, bytes], *, godot_version=(4, 7, 2), flags=0x2) -> bytes:
    """Build a synthetic Godot 4 PCK v4 archive from independent specification."""
    file_base = 112
    body = bytearray()
    meta = []
    for path, payload in sorted(entries.items()):
        rel_offset = len(body)
        body.extend(payload)
        pad = (-len(body)) % 16
        body.extend(b"\x00" * pad)
        meta.append((path, rel_offset, len(payload), hashlib.md5(payload).digest(), 0))
    dir_offset = file_base + len(body)
    header = bytearray(file_base)
    struct.pack_into("<4s5I2Q", header, 0, b"GDPC", 4, *godot_version, flags, file_base, dir_offset)
    directory = bytearray()
    directory.extend(struct.pack("<I", len(meta)))
    for path, rel_offset, size, md5_digest, eflags in meta:
        raw_path = path.encode("utf-8")
        padded_len = ((len(raw_path) + 3) // 4) * 4
        raw_path = raw_path.ljust(padded_len, b"\x00")
        directory.extend(struct.pack("<I", padded_len))
        directory.extend(raw_path)
        directory.extend(struct.pack("<2Q", rel_offset, size))
        directory.extend(md5_digest)
        directory.extend(struct.pack("<I", eflags))
    return bytes(header) + bytes(body) + bytes(directory)


class PckInspectionTests(unittest.TestCase):
    def test_parses_valid_pck_v4_and_rejects_md5_tampering_or_trailing_bytes(self):
        shader = b"shader_type spatial;\nvoid fragment() {}\n"
        remap = b'[remap]\n\npath="res://main.gdc"\n'
        raw = build_pck_v4({"cover.gdshader": shader, "main.gd.remap": remap})

        parsed = audit.parse_pck(raw)
        self.assertEqual(parsed["format_version"], 4)
        self.assertEqual(parsed["godot_version"], "4.7.2")
        self.assertEqual([e["path"] for e in parsed["entries"]], ["cover.gdshader", "main.gd.remap"])
        by_path = {e["path"]: e for e in parsed["entries"]}
        self.assertEqual(by_path["cover.gdshader"]["sha256"], hashlib.sha256(shader).hexdigest())
        self.assertEqual(by_path["main.gd.remap"]["size"], len(remap))

        # Tamper a single byte inside payload -> MD5 mismatch must fail closed.
        tampered = bytearray(raw)
        tampered[112] ^= 0x01
        with self.assertRaises(ValueError):
            audit.parse_pck(bytes(tampered))

        # Trailing unindexed bytes after directory must fail closed.
        with self.assertRaises(ValueError):
            audit.parse_pck(raw + b"hidden")

        # Wrong magic must fail closed.
        with self.assertRaises(ValueError):
            audit.parse_pck(b"NOPE" + raw[4:])


def make_notices(components=None, licenses=None, engine="MIT License text") -> bytes:
    if components is None:
        components = [
            {"name": "Godot Engine", "parts": [{"license": "Expat", "files": ["*"], "copyright": ["Godot"]}]},
            {"name": "CA certificates", "parts": [{"license": "MPL-2.0", "files": ["thirdparty/certs/ca-bundle.crt"], "copyright": ["Mozilla"]}]},
            {"name": "zlib", "parts": [{"license": "Zlib", "files": ["thirdparty/zlib/*"], "copyright": ["Adler"]}]},
            {"name": "glslang", "parts": [{"license": "glslang", "files": ["thirdparty/glslang/*"], "copyright": ["Khronos"]}]},
        ]
    if licenses is None:
        licenses = {
            "Expat": "MIT permissive text",
            "MPL-2.0": "Mozilla Public License Version 2.0 (Secondary License includes GNU General Public License)",
            "Zlib": "zlib license text",
            "glslang": "Bison was removed long ago. 3-Clause BSD License.",
        }
    return json.dumps({"engine": engine, "components": components, "licenses": licenses}).encode("utf-8")


class NoticeAuditTests(unittest.TestCase):
    def test_summarizes_permissive_and_weak_copyleft_notices(self):
        report = audit.audit_notices(make_notices())
        self.assertTrue(report["ok"])
        self.assertEqual(report["component_count"], 4)
        self.assertEqual(report["part_count"], 4)
        self.assertEqual(report["family_counts"]["MIT/Expat"], 1)
        self.assertEqual(report["family_counts"]["Zlib"], 1)
        self.assertEqual(report["family_counts"]["MPL-2.0 (weak copyleft)"], 1)
        self.assertEqual(report["weak_copyleft"], [{"component": "CA certificates", "license": "MPL-2.0"}])
        self.assertEqual(report["findings"], [])

    def test_rejects_copyleft_odbl_commercial_restricted_unknown_and_noassertion(self):
        for bad_license in ("GPL-3.0", "LGPL-2.1", "AGPL-3.0", "ODbL-1.0", "CC-BY-NC-4.0", "CC-BY-ND-4.0", "NOASSERTION", "Unknown", "Proprietary"):
            raw = make_notices(
                components=[{"name": "BadDep", "parts": [{"license": bad_license, "files": ["x"], "copyright": ["y"]}]}],
                licenses={bad_license: "some text"},
            )
            report = audit.audit_notices(raw)
            self.assertFalse(report["ok"], f"Expected failure for {bad_license}")
            self.assertTrue(report["findings"], f"Expected finding for {bad_license}")

    def test_rejects_missing_sections_or_unmapped_license_token(self):
        self.assertFalse(audit.audit_notices(make_notices(engine=""))["ok"])
        self.assertFalse(audit.audit_notices(make_notices(components=[]))["ok"])
        self.assertFalse(audit.audit_notices(make_notices(licenses={}))["ok"])
        raw = make_notices(
            components=[{"name": "Orphan", "parts": [{"license": "Apache-2.0", "files": ["a"], "copyright": ["b"]}]}],
            licenses={"Expat": "MIT"},
        )
        report = audit.audit_notices(raw)
        self.assertFalse(report["ok"])
        self.assertTrue(any("Apache-2.0" in f for f in report["findings"]))


def make_synthetic_package(tmp_dir: Path, *,
                           readme: bytes | None = None,
                           tutorial_cmd: bytes | None = None,
                           operations_cmd: bytes | None = None,
                           notices_bytes: bytes | None = None,
                           extra_pck_entries: dict[str, bytes] | None = None,
                           shader_override: bytes | None = None,
                           assets_license: str = "NOASSERTION",
                           exe_bytes: bytes = b"FAKE-WINDOWS-RELEASE-TEMPLATE-EXE",
                           zip_overrides: dict | None = None) -> tuple[Path, dict]:
    shader = b"shader_type spatial;\nvoid fragment() { ALBEDO = vec3(0.2); }\n"
    pck_entries = {
        ".godot/exported/133200997/export-deadbeef-main.scn": b"BINARY_SCENE_DATA",
        ".godot/global_script_class_cache.cfg": b"list=[]\n",
        ".godot/uid_cache.bin": b"UID_CACHE",
        "main.tscn.remap": b'[remap]\n\npath="res://.godot/exported/133200997/export-deadbeef-main.scn"\n',
        "project.binary": b"PROJECT_BINARY",
        "main.gdc": b"GDC_MAIN_BYTECODE",
        "main.gd.remap": b'[remap]\n\npath="res://main.gdc"\n',
        "courier.gdc": b"GDC_RUNNER_BYTECODE",
        "courier.gd.remap": b'[remap]\n\npath="res://courier.gdc"\n',
        "cover.gdshader": shader if shader_override is None else shader_override,
    }
    if extra_pck_entries:
        pck_entries.update(extra_pck_entries)
    pck_bytes = build_pck_v4(pck_entries)
    notices_raw = make_notices() if notices_bytes is None else notices_bytes
    readme_raw = (desktop.README.replace("\n", "\r\n").encode("utf-8") if readme is None else readme)
    tut_raw = desktop.launcher("tutorial") if tutorial_cmd is None else tutorial_cmd
    ops_raw = desktop.launcher("operations") if operations_cmd is None else operations_cmd

    sources = {
        "lab/encounter/main.gd": hashlib.sha256(b"extends Node\n").hexdigest(),
        "lab/encounter/main.gd.uid": hashlib.sha256(b"uid://main\n").hexdigest(),
        "lab/encounter/runner.gd": hashlib.sha256(b"extends Node3D\n").hexdigest(),
        "lab/districts/courier.gd.uid": hashlib.sha256(b"uid://courier\n").hexdigest(),
        "lab/districts/cover.gdshader": hashlib.sha256(shader).hexdigest(),
        "lab/districts/cover.gdshader.uid": hashlib.sha256(b"uid://cover\n").hexdigest(),
        "lab/relay/main.tscn": hashlib.sha256(b"[gd_scene]\n").hexdigest(),
        "lab/encounter/project.godot": hashlib.sha256(b"config_version=5\n").hexdigest(),
        "game/export_presets.cfg": hashlib.sha256(b"[preset.0]\n").hexdigest(),
    }
    files = {
        "CivicPulse.exe": exe_bytes,
        "CivicPulse.pck": pck_bytes,
        "Godot-notices.json": notices_raw,
        "README.txt": readme_raw,
        "Tutorial.cmd": tut_raw,
        "Operations.cmd": ops_raw,
    }
    payload_sha = {name: hashlib.sha256(data).hexdigest() for name, data in files.items()}
    build_lock = {
        "engine": {
            "version": "4.7.2.stable.official.ed1daf0bf",
            "binaries_sha256": {
                "windows_release_x86_64.exe": hashlib.sha256(b"FAKE-WINDOWS-RELEASE-TEMPLATE-EXE").hexdigest(),
            },
        }
    }
    provenance = {
        "scope": "Private local engineering review only. No release or redistribution.",
        "assets": {
            "origin": "https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor",
            "creator": "Ultimate Surveillance Survivor project contributors",
            "attribution": "Zero State LLC project",
            "changes": "Project originals generated at runtime",
            "license": assets_license,
            "scope": "Repository engineering review only",
            "decision": "Integration owner admits study inputs. Release rights review pending.",
            "build": "scripts/verify_encounter.py with contracts/build-lock.json",
            "records": [
                {"id": "encounter.main", "kind": "visual", "recipe": "lab/encounter/main.gd",
                 "version": "sha256:" + sources["lab/encounter/main.gd"], "output": "enemy silhouettes"},
                {"id": "encounter.runner", "kind": "visual", "recipe": "lab/encounter/runner.gd",
                 "version": "sha256:" + sources["lab/encounter/runner.gd"], "output": "articulated courier"},
            ],
        },
        "source_sha256": sources,
        "payload_sha256": payload_sha,
        "engine": {
            "origin": "https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz",
            "version": "4.7.2.stable.official.ed1daf0bf",
            "editor_sha256": "0" * 64,
            "template": "windows_release_x86_64.exe",
            "license": "MIT",
            "notices": "Godot-notices.json",
        },
        "generated_presets_sha256": "1" * 64,
        "tooling_sha256": {},
    }
    files["provenance.json"] = (json.dumps(provenance, sort_keys=True, indent=2) + "\n").encode("utf-8")
    if zip_overrides:
        files.update(zip_overrides)

    tmp_dir.mkdir(parents=True, exist_ok=True)
    zpath = tmp_dir / "CivicPulse-Windows-x64.zip"
    with zipfile.ZipFile(zpath, "w") as zf:
        for name in sorted(files):
            info = zipfile.ZipInfo(name, (1980, 1, 1, 0, 0, 0))
            info.create_system = 3
            info.external_attr = 0o100644 << 16
            zf.writestr(info, files[name])
    return zpath, build_lock


class ZipPackageAuditTests(unittest.TestCase):
    def test_clean_package_passes_engineering_audit_and_reports_noassertion_release_blocker(self):
        with TemporaryDirectory() as tmp:
            zpath, lock = make_synthetic_package(Path(tmp))
            expected_sha = hashlib.sha256(zpath.read_bytes()).hexdigest()
            report = audit.audit_zip(zpath, build_lock=lock, expected_zip_sha256=expected_sha)
            self.assertTrue(report["engineering_audit_passed"], report["failures"])
            self.assertEqual(report["failures"], [])
            self.assertFalse(report["commercial_release_cleared"])
            self.assertEqual(report["rights"]["third_party_noassertion_count"], 0)
            self.assertEqual(len(report["rights"]["project_noassertion_records"]), 2)
            self.assertTrue(any("NOASSERTION" in b for b in report["release_blockers"]))
            self.assertEqual(report["pck"]["entry_count"], 10)
            self.assertEqual(report["zip"]["sha256"], expected_sha)

    def test_rejects_extra_member_zip_slip_hash_mismatch_and_budget_overflow(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            zpath, lock = make_synthetic_package(root)
            # Expected SHA-256 mismatch
            rep = audit.audit_zip(zpath, build_lock=lock, expected_zip_sha256="f" * 64)
            self.assertFalse(rep["engineering_audit_passed"])
            self.assertTrue(any("SHA-256" in f for f in rep["failures"]))

            # Size budget overflow
            rep_budget = audit.audit_zip(zpath, build_lock=lock, size_budget_bytes=10)
            self.assertFalse(rep_budget["engineering_audit_passed"])
            self.assertTrue(any("budget" in f.lower() for f in rep_budget["failures"]))

            # Extra member / ZIP slip
            bad_zip = root / "slip.zip"
            bad_zip.write_bytes(zpath.read_bytes())
            with zipfile.ZipFile(bad_zip, "a") as zf:
                zf.writestr("../escape.txt", b"bad")
            rep_slip = audit.audit_zip(bad_zip, build_lock=lock)
            self.assertFalse(rep_slip["engineering_audit_passed"])

            # Tampered EXE template vs build-lock.json
            z_bad_exe, lock2 = make_synthetic_package(root / "exe", exe_bytes=b"UNSIGNED-TAMPERED-EXE")
            rep_exe = audit.audit_zip(z_bad_exe, build_lock=lock2)
            self.assertFalse(rep_exe["engineering_audit_passed"])
            self.assertTrue(any("CivicPulse.exe" in f for f in rep_exe["failures"]))

            # Corrupt a byte inside the stored CivicPulse.exe payload -> CRC & hash fail closed
            corrupt_zip = root / "corrupt_crc.zip"
            raw_zip = bytearray(zpath.read_bytes())
            idx = raw_zip.index(b"FAKE-WINDOWS-RELEASE-TEMPLATE-EXE")
            raw_zip[idx] ^= 0xFF
            corrupt_zip.write_bytes(bytes(raw_zip))
            rep_crc = audit.audit_zip(corrupt_zip, build_lock=lock)
            self.assertFalse(rep_crc["engineering_audit_passed"])
            self.assertTrue(any("CRC" in f for f in rep_crc["failures"]))

    def test_rejects_unmapped_pck_entry_shader_mismatch_and_bad_launcher(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            # Unexpected image asset packed in PCK
            (root / "a").mkdir()
            z1, lock1 = make_synthetic_package(root / "a", extra_pck_entries={"stolen.png": b"\x89PNG"})
            rep1 = audit.audit_zip(z1, build_lock=lock1)
            self.assertFalse(rep1["engineering_audit_passed"])
            self.assertTrue(any("stolen.png" in f for f in rep1["failures"]))

            # Shader bytes inside PCK disagree with source_sha256
            (root / "b").mkdir()
            z2, lock2 = make_synthetic_package(root / "b", shader_override=b"shader_type spatial; // altered\n")
            rep2 = audit.audit_zip(z2, build_lock=lock2)
            self.assertFalse(rep2["engineering_audit_passed"])
            self.assertTrue(any("cover.gdshader" in f for f in rep2["failures"]))

            # Tampered launcher forwarding arbitrary args %*
            (root / "c").mkdir()
            z3, lock3 = make_synthetic_package(
                root / "c",
                tutorial_cmd=b'@echo off\r\n"%~dp0CivicPulse.exe" %*\r\n',
            )
            rep3 = audit.audit_zip(z3, build_lock=lock3)
            self.assertFalse(rep3["engineering_audit_passed"])
            self.assertTrue(any("Tutorial.cmd" in f for f in rep3["failures"]))

    def test_rejects_personal_paths_secrets_and_contamination_in_zip_or_pck(self):
        # Construct test payloads dynamically so the test file itself contains no literal markers.
        fake_path = ("C:" + "\\Users\\" + "Alice\\build\r\n").encode("ascii")
        fake_secret = ("token=" + "ghp_" + "1234567890abcdef1234567890").encode("ascii")
        fake_odbl = ("derived from Open" + "StreetMap " + "ODbL").encode("ascii")
        fake_eo = ("imported from eo" + "-data crate").encode("ascii")
        fake_ss = ("copied from SS" + "-godot atlas").encode("ascii")
        samples = [
            ("personal path in README", {"readme": fake_path + desktop.README.replace("\n", "\r\n").encode()}),
            ("secret in PCK", {"extra_pck_entries": {"main.gdc": fake_secret}}),
            ("ODbL marker in PCK", {"extra_pck_entries": {"main.gdc": fake_odbl}}),
            ("Earth Online marker in PCK", {"extra_pck_entries": {"main.gdc": fake_eo}}),
            ("SS-godot marker in PCK", {"extra_pck_entries": {"main.gdc": fake_ss}}),
        ]
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            for idx, (label, kwargs) in enumerate(samples):
                sub = root / f"case_{idx}"
                sub.mkdir()
                zpath, lock = make_synthetic_package(sub, **kwargs)
                rep = audit.audit_zip(zpath, build_lock=lock)
                self.assertFalse(rep["engineering_audit_passed"], f"Expected failure for {label}")


class RepoAndCliAuditTests(unittest.TestCase):
    def test_audit_repo_enforces_clean_shipped_trees_and_reports_missing_license(self):
        with TemporaryDirectory() as tmp:
            repo = Path(tmp)
            (repo / "game").mkdir()
            (repo / "lab").mkdir()
            (repo / "docs").mkdir()
            (repo / "game" / "main.gd").write_text("extends Node\n", encoding="utf-8")
            (repo / "docs" / "source-audit.md").write_text("Reference note citing SS" + "-godot.\n", encoding="utf-8")

            rep = audit.audit_repo(repo)
            self.assertTrue(rep["ok"], rep["failures"])
            self.assertFalse(rep["root_license_present"])
            self.assertTrue(any("LICENSE" in b for b in rep["release_blockers"]))

            # Adding an external binary media file in lab/ must fail closed.
            (repo / "lab" / "leaked.png").write_bytes(b"\x89PNG\r\n")
            rep_media = audit.audit_repo(repo)
            self.assertFalse(rep_media["ok"])
            (repo / "lab" / "leaked.png").unlink()

            # Contamination marker inside shipped source tree game/ must fail closed.
            (repo / "game" / "bad.gd").write_text("# ported from eo" + "-render\n", encoding="utf-8")
            rep_eo = audit.audit_repo(repo)
            self.assertFalse(rep_eo["ok"])
            (repo / "game" / "bad.gd").unlink()

            # Personal path anywhere (even in docs/) must fail closed.
            (repo / "docs" / "note.md").write_text("path=" + "/home/" + "devuser/secret\n", encoding="utf-8")
            rep_path = audit.audit_repo(repo)
            self.assertFalse(rep_path["ok"])

    def test_cli_enforces_engineering_and_commercial_clearance_exit_codes(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            zpath, lock = make_synthetic_package(root)
            lock_path = root / "lock.json"
            lock_path.write_text(json.dumps(lock), encoding="utf-8")
            report_json = root / "audit-report.json"

            # Engineering audit succeeds (exit 0) and writes JSON report.
            rc_eng = audit.main(["--zip", str(zpath), "--build-lock", str(lock_path), "--json", str(report_json)])
            self.assertEqual(rc_eng, 0)
            saved = json.loads(report_json.read_text(encoding="utf-8"))
            self.assertTrue(saved["engineering_audit_passed"])
            self.assertFalse(saved["commercial_release_cleared"])

            # Commercial clearance mode fails closed (exit 1) while NOASSERTION remains unresolved.
            rc_comm = audit.main([
                "--zip", str(zpath), "--build-lock", str(lock_path), "--require-commercial-clearance",
            ])
            self.assertEqual(rc_comm, 1)

    def test_real_repository_passes_engineering_repo_audit_with_honest_missing_license(self):
        rep = audit.audit_repo(audit.ROOT)
        self.assertTrue(rep["ok"], rep["failures"])
        self.assertFalse(rep["root_license_present"])

    def test_audit_repo_inspects_nested_zip_archives_and_zip_audit_detects_repo_source_drift(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = root / "repo"
            (repo / "docs").mkdir(parents=True)
            nested = repo / "docs" / "evidence.zip"
            with zipfile.ZipFile(nested, "w", compression=zipfile.ZIP_DEFLATED) as zf:
                zf.writestr("run.log", "path=" + "C:" + "\\Users\\" + "Dev\\build\n")
            rep_nested = audit.audit_repo(repo)
            self.assertFalse(rep_nested["ok"])
            self.assertTrue(any("evidence.zip:run.log" in f for f in rep_nested["failures"]))

            # Verify audit_zip detects source_sha256 drift against repo_root
            zpath, lock = make_synthetic_package(root / "pkg")
            drift_repo = root / "drift_repo"
            (drift_repo / "lab/encounter").mkdir(parents=True)
            (drift_repo / "lab/encounter/main.gd").write_text("extends Node # tampered\n", encoding="utf-8")
            rep_drift = audit.audit_zip(zpath, build_lock=lock, repo_root=drift_repo)
            self.assertFalse(rep_drift["engineering_audit_passed"])
            self.assertTrue(any("lab/encounter/main.gd" in f for f in rep_drift["failures"]))


if __name__ == "__main__":
    unittest.main()
