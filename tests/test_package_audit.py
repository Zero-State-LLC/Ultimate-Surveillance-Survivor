import contextlib
import hashlib
import io
import json
import os
from pathlib import Path
import struct
import subprocess
from tempfile import TemporaryDirectory
import unittest
import zipfile

from scripts import audit_package as audit
from scripts import private_desktop as desktop


def build_pck_v4(
    entries: dict[str, bytes],
    *,
    godot_version=(4, 7, 2),
    flags=0x2,
    entry_flags_map: dict[str, int] | None = None,
    file_base: int = 112,
    reserved_fill: bytes | None = None,
    pre_base_fill: bytes | None = None,
    gap_fill_byte: int = 0,
    raw_path_map: dict[str, bytes] | None = None,
) -> bytes:
    """Build a synthetic Godot 4 PCK v4 archive from independent specification."""
    body = bytearray()
    meta = []
    for path, payload in sorted(entries.items()):
        rel_offset = len(body)
        body.extend(payload)
        pad = (-len(body)) % 16
        body.extend(bytes([gap_fill_byte]) * pad)
        ef = (entry_flags_map or {}).get(path, 0)
        meta.append((path, rel_offset, len(payload), hashlib.md5(payload).digest(), ef))
    dir_offset = file_base + len(body)
    header = bytearray(file_base)
    struct.pack_into("<4s5I2Q", header, 0, b"GDPC", 4, *godot_version, flags, file_base, dir_offset)
    if reserved_fill is not None:
        header[40 : 40 + len(reserved_fill)] = reserved_fill
    if pre_base_fill is not None and file_base > 112:
        header[112 : 112 + len(pre_base_fill)] = pre_base_fill
    directory = bytearray()
    directory.extend(struct.pack("<I", len(meta)))
    for path, rel_offset, size, md5_digest, eflags in meta:
        raw_path = (raw_path_map or {}).get(path, path.encode("utf-8"))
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

    def test_rejects_pck_v2_truncation_nonzero_flags_dir_overlap_smuggled_gaps_and_unsafe_paths(self):
        # 1. Exact 96-byte truncated PCK v2 buffer must raise ValueError, never struct.error.
        v2_trunc = bytearray(96)
        struct.pack_into("<4s5IQ", v2_trunc, 0, b"GDPC", 2, 4, 7, 2, 0, 96)
        with self.assertRaises(ValueError):
            audit.parse_pck(bytes(v2_trunc))

        # 2. Non-zero entry_flags (encrypted/removal entry) must fail closed.
        for bad_flag in (0x1, 0x2, 0x4):
            raw_flag = build_pck_v4({"main.gdc": b"abc"}, entry_flags_map={"main.gdc": bad_flag})
            with self.assertRaises(ValueError):
                audit.parse_pck(raw_flag)

        # 3. Payload extending past dir_offset in v4 must fail closed.
        raw_ok = build_pck_v4({"main.gdc": b"0123456789abcdef"})
        _, _, _, _, _, _, file_base, dir_offset = struct.unpack_from("<4s5I2Q", raw_ok, 0)
        # Re-encode directory with payload offset pointing into the directory itself.
        tampered_dir = bytearray(raw_ok)
        # Directory starts at dir_offset: u32 count, u32 plen, path, u64 off, u64 size, 16B md5, u32 flags
        (plen,) = struct.unpack_from("<I", tampered_dir, dir_offset + 4)
        off_pos = dir_offset + 8 + plen
        evil_slice = bytes(tampered_dir[dir_offset : dir_offset + 8])
        struct.pack_into("<2Q", tampered_dir, off_pos, dir_offset - file_base, len(evil_slice))
        tampered_dir[off_pos + 16 : off_pos + 32] = hashlib.md5(evil_slice).digest()
        with self.assertRaises(ValueError):
            audit.parse_pck(bytes(tampered_dir))

        # 4. Non-zero smuggled bytes in reserved header, pre-file_base gap, or alignment padding must fail closed.
        with self.assertRaises(ValueError):
            audit.parse_pck(build_pck_v4({"main.gdc": b"abc"}, reserved_fill=b"SECRET"))
        with self.assertRaises(ValueError):
            audit.parse_pck(build_pck_v4({"main.gdc": b"abc"}, file_base=144, pre_base_fill=b"SMUGGLED"))
        with self.assertRaises(ValueError):
            audit.parse_pck(build_pck_v4({"main.gdc": b"abc", "next.gdc": b"xyz"}, gap_fill_byte=0x41))

        # 5. Unsafe entry paths (.., \, leading /, embedded NUL) must fail closed.
        for bad_path in ("../escape.gdc", "dir\\evil.gdc", "/abs.gdc", ".godot/exported/1/../../evil-main.scn"):
            with self.assertRaises(ValueError):
                audit.parse_pck(build_pck_v4({bad_path: b"abc"}))
        with self.assertRaises(ValueError):
            audit.parse_pck(build_pck_v4({"main.gdc": b"abc"}, raw_path_map={"main.gdc": b"main\x00.gdc"}))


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
                           pck_omit: set[str] | None = None,
                           pck_godot_version=(4, 7, 2),
                           shader_override: bytes | None = None,
                           assets_license: str = "NOASSERTION",
                           engine_license: str = "MIT",
                           scope: str = "Private local engineering review only. No release or redistribution.",
                           assets_scope: str = "Repository engineering review only",
                           assets_decision: str = "Integration owner admits study inputs. Release rights review pending.",
                           tooling_sha256: dict | None = None,
                           source_sha256_extra: dict | None = None,
                           provenance_raw: bytes | None = None,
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
    if pck_omit:
        for key in pck_omit:
            pck_entries.pop(key, None)
    if extra_pck_entries:
        pck_entries.update(extra_pck_entries)
    pck_bytes = build_pck_v4(pck_entries, godot_version=pck_godot_version)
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
    if source_sha256_extra:
        sources.update(source_sha256_extra)
    tooling = (
        {"contracts/build-lock.json": hashlib.sha256(b"{}\n").hexdigest()}
        if tooling_sha256 is None
        else tooling_sha256
    )
    files = {
        "CivicPulse.exe": exe_bytes,
        "CivicPulse.pck": pck_bytes,
        "Godot-notices.json": notices_raw,
        "README.txt": readme_raw,
        "Tutorial.cmd": tut_raw,
        "Operations.cmd": ops_raw,
        "Civic Seam.cmd": desktop.launcher("civic-seam"),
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
        "scope": scope,
        "assets": {
            "origin": "https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor",
            "creator": "Ultimate Surveillance Survivor project contributors",
            "attribution": "Zero State LLC project",
            "changes": "Project originals generated at runtime",
            "license": assets_license,
            "scope": assets_scope,
            "decision": assets_decision,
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
            "license": engine_license,
            "notices": "Godot-notices.json",
        },
        "generated_presets_sha256": "1" * 64,
        "tooling_sha256": tooling,
    }
    files["provenance.json"] = (
        (json.dumps(provenance, sort_keys=True, indent=2) + "\n").encode("utf-8")
        if provenance_raw is None
        else provenance_raw
    )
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


def materialize_matching_repo(repo: Path) -> None:
    shader = b"shader_type spatial;\nvoid fragment() { ALBEDO = vec3(0.2); }\n"
    contents = {
        "lab/encounter/main.gd": b"extends Node\n",
        "lab/encounter/main.gd.uid": b"uid://main\n",
        "lab/encounter/runner.gd": b"extends Node3D\n",
        "lab/districts/courier.gd.uid": b"uid://courier\n",
        "lab/districts/cover.gdshader": shader,
        "lab/districts/cover.gdshader.uid": b"uid://cover\n",
        "lab/relay/main.tscn": b"[gd_scene]\n",
        "lab/encounter/project.godot": b"config_version=5\n",
        "game/export_presets.cfg": b"[preset.0]\n",
        "contracts/build-lock.json": b"{}\n",
    }
    for rel, raw in contents.items():
        p = repo / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_bytes(raw)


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

    def test_media_outside_shipped_trees_requires_an_approved_rights_record(self):
        # Regression for the PR #53 P1 finding: generated plates under art/ reached the
        # public tree because media outside game/ and lab/ needed no rights record.
        with TemporaryDirectory() as tmp:
            repo = Path(tmp)
            (repo / "art" / "references").mkdir(parents=True)
            (repo / "docs" / "shots").mkdir(parents=True)
            plate = repo / "art" / "references" / "plate.jpg"
            plate.write_bytes(b"\xff\xd8\xff\xe0generated-plate")
            shot = repo / "docs" / "shots" / "capture.jpg"
            shot.write_bytes(b"\xff\xd8\xff\xe0native-capture")
            clip = repo / "docs" / "shots" / "clip.mp4"
            clip.write_bytes(b"\x00\x00\x00\x18ftypmp42")

            rep = audit.audit_repo(repo)
            self.assertFalse(rep["ok"])
            for name in ("plate.jpg", "capture.jpg", "clip.mp4"):
                self.assertTrue(any(name in f and "rights record" in f for f in rep["failures"]), (name, rep["failures"]))

            def entry(rel, data, **over):
                row = {
                    "path": rel,
                    "sha256": hashlib.sha256(data).hexdigest(),
                    "id": "uss-test-" + Path(rel).stem,
                    "creator": "Zero State, rendered from this repository",
                    "license": "LicenseRef-ZeroState-Commercial",
                    "public_redistribution": "approved",
                    "decision": "Owner-merged PR #0 published this capture",
                }
                row.update(over)
                return row

            register = repo / "art" / "media-register.json"
            plate_bytes = plate.read_bytes()
            shot_bytes = shot.read_bytes()
            clip_bytes = clip.read_bytes()
            base = {
                "schema": audit.MEDIA_REGISTER_SCHEMA,
                "entries": [
                    entry("docs/shots/capture.jpg", shot_bytes),
                    entry("docs/shots/clip.mp4", clip_bytes),
                ],
                "quarantined": [{
                    "id": "uss-ref-test-001",
                    "reason": "Generator terms and redistribution rights not established",
                    "sha256": [hashlib.sha256(plate_bytes).hexdigest()],
                }],
            }
            register.write_text(json.dumps(base), encoding="utf-8")

            # Quarantined digest still present in the tree fails, even when renamed.
            rep_q = audit.audit_repo(repo)
            self.assertFalse(rep_q["ok"])
            self.assertTrue(any("plate.jpg" in f and "quarantined" in f for f in rep_q["failures"]), rep_q["failures"])
            moved = repo / "docs" / "renamed.jpg"
            plate.rename(moved)
            rep_moved = audit.audit_repo(repo)
            self.assertTrue(any("renamed.jpg" in f and "quarantined" in f for f in rep_moved["failures"]), rep_moved["failures"])

            # Removing the quarantined binary leaves only approved, digest-matched media.
            moved.unlink()
            rep_ok = audit.audit_repo(repo)
            self.assertTrue(rep_ok["ok"], rep_ok["failures"])

            # Each weakened field fails closed.
            weakened = {
                "pending decision": {"public_redistribution": "pending"},
                "unapproved license": {"license": "CC-BY-NC-4.0"},
                "empty decision": {"decision": "  "},
                "digest drift": {"sha256": "0" * 64},
            }
            for label, over in weakened.items():
                bad = dict(base, entries=[entry("docs/shots/capture.jpg", shot_bytes, **over),
                                          entry("docs/shots/clip.mp4", clip_bytes)])
                register.write_text(json.dumps(bad), encoding="utf-8")
                rep_bad = audit.audit_repo(repo)
                self.assertFalse(rep_bad["ok"], label)
                self.assertTrue(any("capture.jpg" in f for f in rep_bad["failures"]), (label, rep_bad["failures"]))

            # A register row for a file that no longer exists is stale and fails.
            stale = dict(base, entries=base["entries"] + [entry("docs/shots/gone.png", b"gone")])
            register.write_text(json.dumps(stale), encoding="utf-8")
            rep_stale = audit.audit_repo(repo)
            self.assertTrue(any("gone.png" in f for f in rep_stale["failures"]), rep_stale["failures"])

            # Malformed register cannot approve anything.
            register.write_text("{not json", encoding="utf-8")
            rep_bad_json = audit.audit_repo(repo)
            self.assertFalse(rep_bad_json["ok"])
            self.assertTrue(any("media-register.json" in f for f in rep_bad_json["failures"]), rep_bad_json["failures"])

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

    def test_real_repository_passes_repo_audit_with_root_license(self):
        rep = audit.audit_repo(audit.ROOT)
        self.assertTrue(rep["ok"], rep["failures"])
        self.assertTrue(rep["root_license_present"])
        self.assertEqual(rep["release_blockers"], [])

        # Regression: an empty 0-byte root LICENSE must fail closed in audit_package.py too.
        with TemporaryDirectory() as tmp:
            empty_repo = Path(tmp) / "empty_lic"
            empty_repo.mkdir()
            (empty_repo / "LICENSE").write_text("", encoding="utf-8")
            rep_empty = audit.audit_repo(empty_repo)
            self.assertFalse(rep_empty["root_license_present"])
            self.assertTrue(any("LICENSE" in b for b in rep_empty["release_blockers"]))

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


class HardeningRegressionTests(unittest.TestCase):
    def test_rejects_path_traversal_symlinks_and_empty_tooling_in_provenance(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            outside = root / "outside.txt"
            outside.write_bytes(b"secret outside repo")
            outside_hash = hashlib.sha256(b"secret outside repo").hexdigest()
            repo = root / "repo"
            materialize_matching_repo(repo)

            # Empty tooling_sha256 must fail closed.
            z_empty_tool, lock = make_synthetic_package(root / "empty_tool", tooling_sha256={})
            rep_empty = audit.audit_zip(z_empty_tool, build_lock=lock, repo_root=repo)
            self.assertFalse(rep_empty["engineering_audit_passed"])
            self.assertTrue(any("tooling_sha256" in f for f in rep_empty["failures"]))

            # Traversal, absolute path, drive prefix, backslash, and NUL in source_sha256/tooling_sha256
            bad_keys = ("../outside.txt", "/etc/hosts", "C:/Windows/win.ini", "lab\\evil.gd", "lab/nul\x00.gd")
            for idx, bad_key in enumerate(bad_keys):
                z_bad, lock_b = make_synthetic_package(
                    root / f"trav_{idx}",
                    tooling_sha256={bad_key: outside_hash},
                )
                rep = audit.audit_zip(z_bad, build_lock=lock_b, repo_root=repo)
                self.assertFalse(rep["engineering_audit_passed"], f"Expected failure for {bad_key!r}")

            # Symlink inside repo_root escaping outside must fail closed.
            sym = repo / "scripts" / "escape.py"
            sym.parent.mkdir(parents=True, exist_ok=True)
            sym.symlink_to(outside)
            z_sym, lock_s = make_synthetic_package(
                root / "sym",
                tooling_sha256={"scripts/escape.py": outside_hash},
            )
            rep_sym = audit.audit_zip(z_sym, build_lock=lock_s, repo_root=repo)
            self.assertFalse(rep_sym["engineering_audit_passed"])

    def test_rights_gate_fails_closed_on_disallowed_licenses_lowercase_private_scope_and_omitted_repo(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = root / "repo"
            materialize_matching_repo(repo)
            (repo / "LICENSE").write_text("MIT License\n", encoding="utf-8")

            # Disallowed / unknown / blank assets.license must fail closed on BOTH engineering & commercial.
            for idx, bad_lic in enumerate(("GPL-3.0", "Unknown", "MadeUp-99", "")):
                z, lock = make_synthetic_package(root / f"bad_lic_{idx}", assets_license=bad_lic)
                rep = audit.audit_zip(z, build_lock=lock, repo_root=repo)
                self.assertFalse(rep["engineering_audit_passed"], f"Expected eng failure for {bad_lic!r}")
                self.assertFalse(rep["commercial_release_cleared"], f"Expected comm block for {bad_lic!r}")

            # Lowercase "noassertion" must block commercial release.
            z_low, lock_low = make_synthetic_package(root / "low_na", assets_license="noassertion")
            rep_low = audit.audit_zip(z_low, build_lock=lock_low, repo_root=repo)
            self.assertFalse(rep_low["commercial_release_cleared"])

            # Non-MIT engine.license must fail closed.
            z_eng, lock_eng = make_synthetic_package(root / "bad_eng", engine_license="GPL-3.0")
            rep_eng = audit.audit_zip(z_eng, build_lock=lock_eng, repo_root=repo)
            self.assertFalse(rep_eng["engineering_audit_passed"])

            # Restrictive lowercase scope / assets.scope / assets.decision / blank scope must block commercial release.
            for idx, kwargs in enumerate([
                {"scope": "private local review", "assets_scope": "Commercial release", "assets_decision": "Approved"},
                {"scope": "", "assets_scope": "Commercial release", "assets_decision": "Approved"},
                {"scope": "Commercial release", "assets_scope": "engineering review only", "assets_decision": "Approved"},
                {"scope": "Commercial release", "assets_scope": "Commercial release", "assets_decision": "rights pending"},
            ]):
                z_sc, lock_sc = make_synthetic_package(root / f"scope_{idx}", assets_license="MIT", **kwargs)
                rep_sc = audit.audit_zip(z_sc, build_lock=lock_sc, repo_root=repo)
                self.assertFalse(rep_sc["commercial_release_cleared"], f"Expected commercial block for {kwargs}")

            # Private engineering README blocks commercial release even when other fields are cleared.
            z_priv_readme, lock_pr = make_synthetic_package(
                root / "priv_readme",
                assets_license="MIT",
                scope="Authorized commercial distribution",
                assets_scope="Authorized commercial distribution",
                assets_decision="Approved by Zero State LLC",
            )
            rep_pr = audit.audit_zip(z_priv_readme, build_lock=lock_pr, repo_root=repo)
            self.assertTrue(rep_pr["engineering_audit_passed"], rep_pr["failures"])
            self.assertFalse(rep_pr["commercial_release_cleared"])
            self.assertTrue(any("README.txt" in b for b in rep_pr["release_blockers"]))

            # When --repo is omitted, root LICENSE is unverified -> commercial_release_cleared stays False!
            release_readme = desktop.RELEASE_README.replace("\n", "\r\n").encode("utf-8")
            z_clear, lock_clear = make_synthetic_package(
                root / "cleared",
                readme=release_readme,
                assets_license="MIT",
                scope="Authorized commercial distribution",
                assets_scope="Authorized commercial distribution",
                assets_decision="Approved by Zero State LLC",
            )
            rep_no_repo = audit.audit_zip(z_clear, build_lock=lock_clear)
            self.assertTrue(rep_no_repo["engineering_audit_passed"], rep_no_repo["failures"])
            self.assertFalse(rep_no_repo["commercial_release_cleared"])
            self.assertIsNone(rep_no_repo["rights"]["repo_root_license_present"])

            # With verified repo containing root LICENSE, release README, and cleared rights, commercial clearance passes!
            rep_cleared = audit.audit_zip(z_clear, build_lock=lock_clear, repo_root=repo)
            self.assertTrue(rep_cleared["engineering_audit_passed"], rep_cleared["failures"])
            self.assertTrue(rep_cleared["commercial_release_cleared"], rep_cleared["release_blockers"])

    def test_rejects_pck_engine_version_mismatch_and_missing_required_pck_artifacts(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            z_ver, lock_v = make_synthetic_package(root / "ver", pck_godot_version=(4, 6, 0))
            rep_ver = audit.audit_zip(z_ver, build_lock=lock_v)
            self.assertFalse(rep_ver["engineering_audit_passed"])
            self.assertTrue(any("4.6.0" in f for f in rep_ver["failures"]))

            for idx, omitted in enumerate(("project.binary", ".godot/uid_cache.bin", ".godot/global_script_class_cache.cfg", "cover.gdshader")):
                z_m, lock_m = make_synthetic_package(root / f"omit_{idx}", pck_omit={omitted})
                rep_m = audit.audit_zip(z_m, build_lock=lock_m)
                self.assertFalse(rep_m["engineering_audit_passed"], f"Expected failure when omitting {omitted}")

    def test_audit_repo_catches_unicode_filenames_and_signing_key_extensions(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            repo = root / "gitrepo"
            (repo / "game").mkdir(parents=True)
            (repo / "docs").mkdir(parents=True)
            (repo / "LICENSE").write_text("MIT\n", encoding="utf-8")
            subprocess.run(["git", "init", "-q", str(repo)], check=True)
            # Non-ASCII tracked media file inside game/ must NOT be dropped by git ls-files quoting.
            uni = repo / "game" / "夜.png"
            uni.write_bytes(b"\x89PNG\r\n")
            subprocess.run(["git", "-C", str(repo), "add", "game/夜.png"], check=True)
            rep_uni = audit.audit_repo(repo)
            self.assertFalse(rep_uni["ok"])
            self.assertTrue(any("夜.png" in f for f in rep_uni["failures"]))
            uni.unlink()
            subprocess.run(["git", "-C", str(repo), "rm", "-q", "--cached", "game/夜.png"], check=True)

            # Signing / private key extensions must be rejected anywhere in the repository.
            for ext in (".pfx", ".p12", ".pem", ".key", ".p8", ".jks", ".keystore"):
                key_file = repo / "docs" / f"signing{ext}"
                key_file.write_bytes(b"dummy key material")
                rep_key = audit.audit_repo(repo)
                self.assertFalse(rep_key["ok"], f"Expected failure for {ext}")
                key_file.unlink()

    def test_detects_json_escaped_paths_bare_home_paths_extended_secrets_and_eo_crates(self):
        # Dynamically construct every test string so no literal markers appear in source.
        vectors = [
            ("json-escaped win path", "C:" + "\\\\Users\\\\" + "Alice\\\\proj"),
            ("bare linux home path", "dir=" + "/home/" + "alice"),
            ("bare mac users path", "dir=" + "/Users/" + "bob"),
            ("gho oauth token", "gh" + "o_" + "1234567890abcdef1234567890"),
            ("ghu user token", "gh" + "u_" + "1234567890abcdef1234567890"),
            ("ghs server token", "gh" + "s_" + "1234567890abcdef1234567890"),
            ("ghr refresh token", "gh" + "r_" + "1234567890abcdef1234567890"),
            ("aws asia temp key", "AS" + "IA" + "0123456789ABCDEF"),
            ("sk-proj key", "sk" + "-proj-" + "abc_def-1234567890123456"),
            ("sk-ant key", "sk" + "-ant-" + "api03-1234567890_abcdef123456"),
            ("encrypted pem key", "-----BEGIN " + "ENCRYPTED PRIVATE" + " KEY-----"),
            ("pgp private key", "-----BEGIN " + "PGP PRIVATE KEY" + " BLOCK-----"),
            ("eo-streetscape", "crate eo" + "-streetscape"),
            ("eo-props", "crate eo" + "-props"),
            ("eo-look", "crate eo" + "-look"),
            ("eo-sky", "crate eo" + "-sky"),
            ("eo-water", "crate eo" + "-water"),
            ("eo-sim", "crate eo" + "-sim"),
            ("eo-agents", "crate eo" + "-agents"),
        ]
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            for idx, (label, payload) in enumerate(vectors):
                z, lock = make_synthetic_package(
                    root / f"vec_{idx}",
                    extra_pck_entries={"main.gdc": payload.encode("utf-8")},
                )
                rep = audit.audit_zip(z, build_lock=lock)
                self.assertFalse(rep["engineering_audit_passed"], f"Missed vector: {label}")

            # Signing key file inside PCK must also fail closed.
            z_key, lock_k = make_synthetic_package(root / "pck_key", extra_pck_entries={"cert.pfx": b"p12"})
            self.assertFalse(audit.audit_zip(z_key, build_lock=lock_k)["engineering_audit_passed"])

    def test_handles_malformed_json_types_encrypted_zip_zip_bomb_empty_lock_and_repo_cli_blockers(self):
        # 1. Non-dict JSON in audit_notices must fail cleanly (no AttributeError/TypeError).
        for bad_json in (b"[]", b"null", b'"hello"', b"123"):
            rep_n = audit.audit_notices(bad_json)
            self.assertFalse(rep_n["ok"])

        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            # 2. Non-dict JSON in provenance.json must fail cleanly without crashing.
            for idx, bad_prov in enumerate((b"[]", b"null", b'{"assets": [], "engine": null, "payload_sha256": 5}')):
                z, lock = make_synthetic_package(root / f"prov_{idx}", provenance_raw=bad_prov)
                rep = audit.audit_zip(z, build_lock=lock)
                self.assertFalse(rep["engineering_audit_passed"])

            # 3. Empty / incomplete build_lock must fail closed.
            z_ok, _ = make_synthetic_package(root / "ok_for_lock")
            self.assertFalse(audit.audit_zip(z_ok, build_lock={})["engineering_audit_passed"])
            self.assertFalse(audit.audit_zip(z_ok, build_lock={"engine": {}})["engineering_audit_passed"])

            # 4. ZIP bomb (highly compressed large payload exceeding budget) must fail before reading full data.
            bomb = root / "bomb.zip"
            with zipfile.ZipFile(bomb, "w", compression=zipfile.ZIP_DEFLATED) as zf:
                zf.writestr("CivicPulse.exe", b"\x00" * (2 * 1024 * 1024))
            rep_bomb = audit.audit_zip(bomb, build_lock={"engine": {"version": "4.7.2", "binaries_sha256": {"windows_release_x86_64.exe": "0" * 64}}}, size_budget_bytes=4096)
            self.assertFalse(rep_bomb["engineering_audit_passed"])
            self.assertTrue(any("budget" in f.lower() for f in rep_bomb["failures"]))

            # 5. Encrypted ZIP entry flag must fail cleanly without unhandled RuntimeError.
            enc = root / "encrypted.zip"
            raw_enc = bytearray(z_ok.read_bytes())
            # Flip general purpose bit 0 (encrypted) in first local header (offset 6) & central dir.
            raw_enc[6] |= 0x01
            cd_idx = raw_enc.index(b"PK\x01\x02")
            raw_enc[cd_idx + 8] |= 0x01
            enc.write_bytes(bytes(raw_enc))
            rep_enc = audit.audit_zip(enc, build_lock={"engine": {"version": "4.7.2.stable.official.ed1daf0bf", "binaries_sha256": {"windows_release_x86_64.exe": hashlib.sha256(b"FAKE-WINDOWS-RELEASE-TEMPLATE-EXE").hexdigest()}}})
            self.assertFalse(rep_enc["engineering_audit_passed"])

            # 6. Encrypted nested ZIP in audit_repo must fail cleanly without crashing.
            repo_enc = root / "repo_enc"
            (repo_enc / "docs").mkdir(parents=True)
            (repo_enc / "docs" / "locked.zip").write_bytes(bytes(raw_enc))
            rep_repo_enc = audit.audit_repo(repo_enc)
            self.assertFalse(rep_repo_enc["ok"])

            # 7. --repo-only CLI prints BLOCKER lines from repo.release_blockers.
            repo_no_lic = root / "repo_no_lic"
            (repo_no_lic / "docs").mkdir(parents=True)
            (repo_no_lic / "docs" / "a.md").write_text("ok\n", encoding="utf-8")
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                rc = audit.main(["--repo", str(repo_no_lic)])
            self.assertEqual(rc, 0)
            self.assertIn("BLOCKER:", buf.getvalue())
            self.assertIn("LICENSE", buf.getvalue())

    def test_empty_provenance_object_cannot_bypass_exe_pin_or_commercial_clearance(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            # Adversarial exploit: provenance.json == {} + backdoored EXE + 0-script minimal PCK.
            z_exploit, lock = make_synthetic_package(
                root / "exploit",
                exe_bytes=b"BACKDOORED-EXE-PAYLOAD",
                pck_omit={"main.gdc", "main.gd.remap", "courier.gdc", "courier.gd.remap", "cover.gdshader"},
                provenance_raw=b"{}",
            )
            rep = audit.audit_zip(z_exploit, build_lock=lock)
            self.assertFalse(rep["engineering_audit_passed"])
            self.assertFalse(rep["commercial_release_cleared"])
            self.assertTrue(any("CivicPulse.exe" in f for f in rep["failures"]), rep["failures"])
            self.assertTrue(any("payload_sha256" in f for f in rep["failures"]), rep["failures"])
            self.assertTrue(any("LICENSE" in b for b in rep["release_blockers"]), rep["release_blockers"])

            lock_path = root / "lock.json"
            lock_path.write_text(json.dumps(lock), encoding="utf-8")
            rc = audit.main([
                "--zip", str(z_exploit), "--build-lock", str(lock_path), "--require-commercial-clearance",
            ])
            self.assertEqual(rc, 1)

    def test_rejects_nonexistent_or_file_repo_and_json_null_build_lock(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            missing = root / "does_not_exist"
            rep_missing = audit.audit_repo(missing)
            self.assertFalse(rep_missing["ok"])

            regular_file = root / "not_a_dir.txt"
            regular_file.write_text("hi\n", encoding="utf-8")
            rep_file = audit.audit_repo(regular_file)
            self.assertFalse(rep_file["ok"])

            # CLI --repo on nonexistent directory must exit 1.
            self.assertEqual(audit.main(["--repo", str(missing)]), 1)

            # Explicit build_lock=None and CLI --build-lock containing JSON null must fail closed!
            z_ok, _ = make_synthetic_package(root / "ok_zip")
            rep_none = audit.audit_zip(z_ok, build_lock=None)
            self.assertFalse(rep_none["engineering_audit_passed"])

            null_lock = root / "null_lock.json"
            null_lock.write_text("null\n", encoding="utf-8")
            self.assertEqual(audit.main(["--zip", str(z_ok), "--build-lock", str(null_lock)]), 1)

    def test_reconcile_pck_requires_provenance_sources_for_scene_project_uid_and_scripts(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            # Base valid package, then drop one required source_sha256 entry at a time.
            for idx, drop_keys in enumerate([
                {"lab/relay/main.tscn"},
                {"lab/encounter/project.godot"},
                {"lab/encounter/main.gd.uid", "lab/districts/courier.gd.uid", "lab/districts/cover.gdshader.uid"},
            ]):
                sub = root / f"drop_{idx}"
                z_base, lock = make_synthetic_package(sub)
                with zipfile.ZipFile(z_base, "r") as zf:
                    prov = json.loads(zf.read("provenance.json").decode("utf-8"))
                for k in drop_keys:
                    prov["source_sha256"].pop(k, None)
                z_bad, lock2 = make_synthetic_package(
                    root / f"drop_bad_{idx}",
                    provenance_raw=(json.dumps(prov, sort_keys=True, indent=2) + "\n").encode("utf-8"),
                )
                rep = audit.audit_zip(z_bad, build_lock=lock2)
                self.assertFalse(rep["engineering_audit_passed"], f"Expected failure when omitting {drop_keys}")

            # 0-script package (no .gd in source_sha256 and no .gdc in PCK) must also fail closed.
            z_zero_base, _ = make_synthetic_package(
                root / "zero_base",
                pck_omit={"main.gdc", "main.gd.remap", "courier.gdc", "courier.gd.remap"},
            )
            with zipfile.ZipFile(z_zero_base, "r") as zf:
                prov = json.loads(zf.read("provenance.json").decode("utf-8"))
            prov["source_sha256"].pop("lab/encounter/main.gd")
            prov["source_sha256"].pop("lab/encounter/runner.gd")
            z_zero, lock_z = make_synthetic_package(
                root / "zero_gd",
                pck_omit={"main.gdc", "main.gd.remap", "courier.gdc", "courier.gd.remap"},
                provenance_raw=(json.dumps(prov, sort_keys=True, indent=2) + "\n").encode("utf-8"),
            )
            rep_zero = audit.audit_zip(z_zero, build_lock=lock_z)
            self.assertFalse(rep_zero["engineering_audit_passed"])

    def test_rejects_unknown_pck_flags_non_string_scope_non_dict_records_and_symlinks(self):
        # 1. Unknown PCK header flags bits must raise ValueError.
        for bad_flags in (0x4, 0x6, 0x80):
            with self.assertRaises(ValueError):
                audit.parse_pck(build_pck_v4({"main.gdc": b"abc"}, flags=bad_flags))

        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            # 2. Non-string scope / decision and non-dict assets.records elements must fail closed.
            z_base, _ = make_synthetic_package(root / "base_types")
            with zipfile.ZipFile(z_base, "r") as zf:
                base_prov = json.loads(zf.read("provenance.json").decode("utf-8"))
            for idx, mut in enumerate([
                lambda p: p.__setitem__("scope", 123),
                lambda p: p["assets"].__setitem__("decision", ["pending"]),
                lambda p: p["assets"].__setitem__("records", ["not-a-dict"]),
            ]):
                p_copy = json.loads(json.dumps(base_prov))
                mut(p_copy)
                z_mut, lock_m = make_synthetic_package(
                    root / f"mut_{idx}",
                    provenance_raw=(json.dumps(p_copy, sort_keys=True, indent=2) + "\n").encode("utf-8"),
                )
                rep = audit.audit_zip(z_mut, build_lock=lock_m)
                self.assertFalse(rep["engineering_audit_passed"], f"Expected failure for mutation {idx}")

            # 3. Dangling symlink in shipped tree and symlinked key file in docs/ must fail closed (both plain & git).
            repo = root / "symrepo"
            (repo / "game").mkdir(parents=True)
            (repo / "docs").mkdir(parents=True)
            (repo / "LICENSE").write_text("MIT\n", encoding="utf-8")
            subprocess.run(["git", "init", "-q", str(repo)], check=True)

            dangling = repo / "game" / "dangling.gd"
            dangling.symlink_to(root / "nonexistent_target.gd")
            rep_dang = audit.audit_repo(repo)
            self.assertFalse(rep_dang["ok"])
            dangling.unlink()

            key_sym = repo / "docs" / "link.pem"
            key_sym.symlink_to(root / "nonexistent_key.pem")
            rep_ksym = audit.audit_repo(repo)
            self.assertFalse(rep_ksym["ok"])
            key_sym.unlink()


if __name__ == "__main__":
    unittest.main()
