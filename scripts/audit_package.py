"""Automated A16/A17/A18 provenance, rights, notice, archive, and PCK audit."""
import argparse
import collections
import hashlib
import json
from pathlib import Path
import re
import struct
import subprocess
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[1]
EXPECTED_ZIP_MEMBERS = frozenset({
    "CivicPulse.exe",
    "CivicPulse.pck",
    "Godot-notices.json",
    "Operations.cmd",
    "README.txt",
    "Tutorial.cmd",
    "provenance.json",
})
DEFAULT_BUDGET_BYTES = 200 * 1024 * 1024
DECIMAL_BUDGET_BYTES = 200_000_000
EXPECTED_LAUNCHERS = {
    "Tutorial.cmd": b'@echo off\r\nsetlocal DisableDelayedExpansion\r\n"%~dp0CivicPulse.exe" -- --tutorial\r\n',
    "Operations.cmd": b'@echo off\r\nsetlocal DisableDelayedExpansion\r\n"%~dp0CivicPulse.exe" -- --operations\r\n',
}
README_REQUIRED_MARKERS = (
    "Local engineering review only",
    "Keep this unsigned Windows x64 study private",
    "%APPDATA%\\ultimate-encounter-test\\ultimate-v3",
    "provenance.json",
    "Godot-notices.json",
)

SCAN_PATTERNS = {
    "personal_path": re.compile(
        r"(?i)(?:[A-Z]:\\Users\\|[A-Z]:/Users/|/home/[A-Za-z0-9_.-]+/|/mnt/[a-z]/Users/|/Users/[A-Za-z0-9_.-]+/)"
    ),
    "secret_token": re.compile(
        r"(?:ghp_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|AKIA[0-9A-Z]{16}|"
        r"-----BEGIN (?:RSA |EC |DSA |OPENSSH )?PRIVATE KEY-----|"
        r"xox[baprs]-[A-Za-z0-9-]{10,}|sk-[A-Za-z0-9]{20,})"
    ),
    "earth_online": re.compile(r"(?i)\b(?:eo-data|eo-render|eo-kit|eo-street|eo-world|earthonline|duolahypercho)\b"),
    "odbl_dataset": re.compile(r"(?i)\b(?:odbl|openstreetmap|datasf|overpass)\b"),
    "legacy_ss_repo": re.compile(r"(?i)\b(?:SS-godot|SS-runtime|SS-specs)\b"),
}
FORBIDDEN_MEDIA_EXTS = frozenset({
    ".png", ".jpg", ".jpeg", ".webp", ".bmp", ".tga", ".dds", ".hdr", ".exr",
    ".glb", ".gltf", ".fbx", ".obj", ".blend", ".dae",
    ".wav", ".ogg", ".mp3", ".flac", ".opus",
    ".ttf", ".otf", ".woff", ".woff2",
    ".osm", ".pbf", ".geojson", ".shp", ".gpkg", ".mbtiles",
})

PCK_MAGIC = b"GDPC"
PACK_FLAG_ENCRYPTED_DIR = 0x1
PACK_FLAG_REL_FILEBASE = 0x2

# Explicit allowlist of audited third-party license identifiers from Godot Engine notices.
# Any unlisted, copyleft (GPL/LGPL/AGPL), ODbL, non-commercial, unknown, or NOASSERTION
# token fails closed.
AUDITED_NOTICE_FAMILIES = {
    "Expat": "MIT/Expat",
    "MIT": "MIT/Expat",
    "MIT-0": "MIT/Expat",
    "X11": "MIT/Expat",
    "HarfBuzz": "MIT/Expat",
    "BSD-2-clause": "BSD",
    "BSD-3-clause": "BSD",
    "Zlib": "Zlib",
    "Apache-2.0": "Apache-2.0",
    "BSL-1.0": "Boost",
    "CC0-1.0": "Public Domain / CC0 / Unlicense",
    "Unlicense": "Public Domain / CC0 / Unlicense",
    "OFL-1.1": "OFL-1.1 (fonts)",
    "FTL": "FreeType (FTL)",
    "IJG": "IJG (libjpeg)",
    "Unicode": "Unicode",
    "CC-BY-4.0": "CC-BY-4.0 (attribution)",
    "glslang": "BSD/MIT/Apache (glslang)",
    "WOL": "Wide Open License",
    "MPL-2.0": "MPL-2.0 (weak copyleft)",
}
WEAK_COPYLEFT_TOKENS = frozenset({"MPL-2.0"})
DISALLOWED_LICENSE_RE = re.compile(
    r"(?i)\b(?:gpl|lgpl|agpl|sspl|odbl|noassertion|unknown|proprietary|cc-by-nc|cc-by-nd)\b"
)


def parse_pck(data: bytes) -> dict:
    """Parse a Godot 4 PCK binary (format v2/v3/v4) and verify every entry MD5."""
    if len(data) < 96 or data[:4] != PCK_MAGIC:
        raise ValueError("Invalid Godot PCK header or magic")
    fmt_ver, major, minor, patch, flags = struct.unpack_from("<5I", data, 4)
    if fmt_ver not in (2, 3, 4):
        raise ValueError(f"Unsupported Godot PCK format version: {fmt_ver}")
    if flags & PACK_FLAG_ENCRYPTED_DIR:
        raise ValueError("Encrypted PCK directory is not supported for provenance audit")
    if fmt_ver == 2:
        (file_base,) = struct.unpack_from("<Q", data, 24)
        dir_offset = 96
        if file_base < dir_offset or file_base > len(data):
            raise ValueError("Invalid PCK v2 file_base offset")
    else:
        if len(data) < 112:
            raise ValueError("Truncated Godot PCK v3/v4 header")
        file_base, dir_offset = struct.unpack_from("<2Q", data, 24)
        if file_base < 112 or dir_offset < file_base or dir_offset + 4 > len(data):
            raise ValueError("Invalid PCK v3/v4 header offsets")

    pos = dir_offset
    (file_count,) = struct.unpack_from("<I", data, pos)
    pos += 4
    entries = []
    seen_paths = set()
    for _ in range(file_count):
        if pos + 4 > len(data):
            raise ValueError("Truncated PCK file table entry length")
        (path_len,) = struct.unpack_from("<I", data, pos)
        pos += 4
        if path_len == 0 or pos + path_len + 36 > len(data):
            raise ValueError("Truncated PCK file table entry metadata")
        raw_path = data[pos : pos + path_len]
        pos += path_len
        path_str = raw_path.rstrip(b"\x00").decode("utf-8")
        if not path_str or path_str in seen_paths:
            raise ValueError(f"Invalid or duplicate PCK entry path: {path_str!r}")
        seen_paths.add(path_str)
        offset, size = struct.unpack_from("<2Q", data, pos)
        pos += 16
        expected_md5 = data[pos : pos + 16]
        pos += 16
        (entry_flags,) = struct.unpack_from("<I", data, pos)
        pos += 4
        abs_offset = file_base + offset if (flags & PACK_FLAG_REL_FILEBASE) else offset
        if abs_offset < file_base or abs_offset + size > len(data):
            raise ValueError(f"Out-of-bounds PCK payload for {path_str}")
        payload = data[abs_offset : abs_offset + size]
        actual_md5 = hashlib.md5(payload).digest()
        if actual_md5 != expected_md5:
            raise ValueError(f"MD5 mismatch inside PCK for {path_str}")
        entries.append({
            "path": path_str,
            "offset": abs_offset,
            "size": size,
            "md5": actual_md5.hex(),
            "sha256": hashlib.sha256(payload).hexdigest(),
            "flags": entry_flags,
            "data": payload,
        })

    if fmt_ver >= 3 and pos != len(data):
        raise ValueError(f"Unexpected trailing bytes after PCK directory: {len(data) - pos}")
    return {
        "format_version": fmt_ver,
        "godot_version": f"{major}.{minor}.{patch}",
        "flags": flags,
        "file_base": file_base,
        "dir_offset": dir_offset,
        "entries": entries,
    }


def _split_license_tokens(expr: str) -> list[str]:
    return [tok.strip() for tok in re.split(r"\s+(?:and|or)\s+", expr.strip()) if tok.strip()]


def audit_notices(raw: bytes) -> dict:
    """Audit Godot-notices.json for completeness and disallowed third-party licenses."""
    findings = []
    try:
        data = json.loads(raw.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        return {"ok": False, "findings": [f"Invalid Godot-notices.json: {exc}"],
                "component_count": 0, "part_count": 0, "license_text_count": 0,
                "license_counts": {}, "family_counts": {}, "weak_copyleft": []}

    engine = data.get("engine")
    components = data.get("components")
    licenses = data.get("licenses")
    if not isinstance(engine, str) or not engine.strip():
        findings.append("Godot-notices.json missing non-empty engine license text")
    if not isinstance(components, list) or not components:
        findings.append("Godot-notices.json missing non-empty components list")
        components = []
    if not isinstance(licenses, dict) or not licenses:
        findings.append("Godot-notices.json missing non-empty licenses dictionary")
        licenses = {}

    for lic_key, lic_text in licenses.items():
        if not isinstance(lic_text, str) or not lic_text.strip():
            findings.append(f"Godot-notices.json has empty license text for {lic_key!r}")
        if DISALLOWED_LICENSE_RE.search(lic_key) or lic_key not in AUDITED_NOTICE_FAMILIES:
            findings.append(f"Godot-notices.json contains disallowed or unaudited license key: {lic_key!r}")

    license_counts = collections.Counter()
    family_counts = collections.Counter()
    weak_copyleft = []
    part_count = 0

    for comp in components:
        name = comp.get("name") if isinstance(comp, dict) else None
        parts = comp.get("parts") if isinstance(comp, dict) else None
        if not name or not isinstance(parts, list) or not parts:
            findings.append(f"Malformed component entry in Godot-notices.json: {name!r}")
            continue
        for part in parts:
            part_count += 1
            expr = part.get("license", "") if isinstance(part, dict) else ""
            if not isinstance(expr, str) or not expr.strip():
                findings.append(f"Component {name!r} has missing license expression")
                continue
            license_counts[expr] += 1
            tokens = _split_license_tokens(expr)
            part_families = set()
            for tok in tokens:
                if DISALLOWED_LICENSE_RE.search(tok):
                    findings.append(f"Component {name!r} has disallowed license token: {tok!r}")
                    continue
                if tok not in licenses:
                    findings.append(f"Component {name!r} references license token missing from licenses dict: {tok!r}")
                family = AUDITED_NOTICE_FAMILIES.get(tok)
                if family is None:
                    findings.append(f"Component {name!r} uses unaudited license token: {tok!r}")
                    continue
                part_families.add(family)
                if tok in WEAK_COPYLEFT_TOKENS:
                    weak_copyleft.append({"component": name, "license": tok})
            if len(part_families) == 1:
                family_counts[next(iter(part_families))] += 1
            elif len(part_families) > 1:
                family_counts["Dual/Combined (" + " + ".join(sorted(part_families)) + ")"] += 1

    return {
        "ok": not findings,
        "component_count": len(components),
        "part_count": part_count,
        "license_text_count": len(licenses),
        "license_counts": dict(sorted(license_counts.items())),
        "family_counts": dict(sorted(family_counts.items())),
        "weak_copyleft": weak_copyleft,
        "findings": findings,
    }


def _sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def _sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def _scan_text(label: str, text: str, *, include_contamination: bool = True) -> list[str]:
    issues = []
    keys = tuple(SCAN_PATTERNS) if include_contamination else ("personal_path", "secret_token")
    for kind in keys:
        match = SCAN_PATTERNS[kind].search(text)
        if match:
            issues.append(f"{label} matched disallowed {kind} pattern")
    return issues


def _reconcile_pck(parsed_pck: dict, source_sha256: dict[str, str], failures: list[str]) -> dict:
    staged_to_src = {}
    for rel, digest in source_sha256.items():
        staged_name = "courier.gd" if rel == "lab/encounter/runner.gd" else Path(rel).name
        staged_to_src[staged_name] = (rel, digest)

    categories = collections.Counter()
    gdc_stems = set()
    remap_stems = set()
    scene_remaps = set()
    exported_scenes = set()
    inventory = []

    for entry in parsed_pck["entries"]:
        p = entry["path"]
        data = entry["data"]
        sha = entry["sha256"]
        ext = Path(p).suffix.lower()
        if ext in FORBIDDEN_MEDIA_EXTS:
            failures.append(f"PCK contains disallowed external media/data file: {p}")

        failures.extend(_scan_text(f"CivicPulse.pck:{p}", data.decode("latin-1")))

        mapped_source = None
        category = None
        if p.endswith(".gdc"):
            src_name = p[:-4] + ".gd"
            if src_name in staged_to_src:
                mapped_source = staged_to_src[src_name][0]
                category = "compiled_gdscript"
                gdc_stems.add(p[:-4])
            else:
                failures.append(f"Unmapped compiled script in PCK: {p}")
        elif p.endswith(".gd.remap"):
            src_name = p[:-6]
            stem = p[:-9]
            expected_remap = f'[remap]\n\npath="res://{stem}.gdc"\n'.encode("utf-8")
            if src_name in staged_to_src:
                mapped_source = staged_to_src[src_name][0]
                category = "gdscript_remap"
                remap_stems.add(stem)
                if data.replace(b"\r\n", b"\n").strip() != expected_remap.strip():
                    failures.append(f"Unexpected .gd.remap target in PCK: {p}")
            else:
                failures.append(f"Unmapped script remap in PCK: {p}")
        elif p.endswith(".gdshader"):
            if p in staged_to_src:
                rel, expected_dig = staged_to_src[p]
                mapped_source = rel
                category = "shader_source"
                if sha != expected_dig:
                    failures.append(f"Shader SHA-256 mismatch inside PCK for {p}")
            else:
                failures.append(f"Unmapped shader in PCK: {p}")
        elif p == "main.tscn.remap":
            mapped_source = "lab/relay/main.tscn"
            category = "scene_remap"
            text = data.decode("utf-8", errors="replace")
            m = re.search(r'path="res://([^"]+)"', text)
            if not m:
                failures.append("Malformed main.tscn.remap inside PCK")
            else:
                scene_remaps.add(m.group(1))
        elif p.startswith(".godot/exported/") and p.endswith("-main.scn"):
            mapped_source = "lab/relay/main.tscn"
            category = "compiled_scene"
            exported_scenes.add(p)
        elif p == "project.binary":
            mapped_source = "lab/encounter/project.godot"
            category = "compiled_project"
        elif p == ".godot/uid_cache.bin":
            mapped_source = "staged *.uid files"
            category = "uid_cache"
        elif p == ".godot/global_script_class_cache.cfg":
            mapped_source = "Godot export class cache"
            category = "class_cache"
        else:
            failures.append(f"Unexpected unmapped PCK entry: {p}")

        if category:
            categories[category] += 1
        inventory.append({
            "path": p,
            "category": category or "unmapped",
            "source": mapped_source,
            "size": entry["size"],
            "sha256": sha,
        })

    if gdc_stems != remap_stems:
        failures.append(f"PCK .gdc and .gd.remap mismatch: diff={sorted(gdc_stems ^ remap_stems)}")
    if scene_remaps != exported_scenes or not exported_scenes:
        failures.append("PCK main.tscn.remap does not match exported binary scene")

    expected_gd_count = sum(1 for rel in source_sha256 if rel.endswith(".gd"))
    if len(gdc_stems) != expected_gd_count:
        failures.append(f"PCK compiled script count ({len(gdc_stems)}) != provenance .gd count ({expected_gd_count})")

    return {
        "format_version": parsed_pck["format_version"],
        "godot_version": parsed_pck["godot_version"],
        "entry_count": len(parsed_pck["entries"]),
        "categories": dict(sorted(categories.items())),
        "inventory": inventory,
    }


def _load_default_build_lock() -> dict:
    return json.loads((ROOT / "contracts/build-lock.json").read_text(encoding="utf-8"))


def audit_zip(
    zip_path: Path,
    *,
    build_lock: dict | None = None,
    expected_zip_sha256: str | None = None,
    repo_root: Path | None = None,
    size_budget_bytes: int = DEFAULT_BUDGET_BYTES,
) -> dict:
    """Enforce A16/A17 invariants against a built CivicPulse-Windows-x64.zip."""
    zip_path = Path(zip_path)
    lock = _load_default_build_lock() if build_lock is None else build_lock
    failures: list[str] = []
    release_blockers: list[str] = []

    if not zip_path.is_file():
        return {
            "engineering_audit_passed": False,
            "commercial_release_cleared": False,
            "failures": [f"ZIP archive does not exist: {zip_path.name}"],
            "release_blockers": ["Archive missing"],
            "zip": {}, "pck": {}, "notices": {}, "provenance": {}, "rights": {},
        }

    actual_zip_sha = _sha256_file(zip_path)
    zip_size = zip_path.stat().st_size
    if expected_zip_sha256 is not None and actual_zip_sha != expected_zip_sha256.lower():
        failures.append(f"ZIP SHA-256 mismatch: expected {expected_zip_sha256.lower()}, got {actual_zip_sha}")

    members_data: dict[str, bytes] = {}
    members_meta: dict[str, dict] = {}
    unpacked_total = 0

    try:
        with zipfile.ZipFile(zip_path, "r") as zf:
            bad_crc = zf.testzip()
            if bad_crc is not None:
                failures.append(f"ZIP CRC verification failed on member: {bad_crc}")
            if zf.comment:
                failures.append("ZIP archive has unexpected non-empty comment")
            infos = zf.infolist()
            names = [i.filename for i in infos]
            for name in names:
                if ".." in Path(name).parts or name.startswith(("/", "\\")) or "\\" in name:
                    failures.append(f"ZIP slip / unsafe path member detected: {name!r}")
            if len(names) != len(set(names)):
                failures.append("ZIP archive contains duplicate member names")
            if names != sorted(EXPECTED_ZIP_MEMBERS):
                failures.append(f"ZIP member allowlist/order mismatch: got {names}")
            if infos and infos[0].header_offset != 0:
                failures.append(f"Unexpected leading bytes before first ZIP entry: {infos[0].header_offset}")

            for info in infos:
                if info.compress_type != zipfile.ZIP_STORED:
                    failures.append(f"ZIP member {info.filename} must use ZIP_STORED (got {info.compress_type})")
                if info.date_time != (1980, 1, 1, 0, 0, 0):
                    failures.append(f"ZIP member {info.filename} has non-deterministic timestamp {info.date_time}")
                if info.create_system != 3 or info.external_attr != (0o100644 << 16):
                    failures.append(f"ZIP member {info.filename} has unexpected system/attr metadata")
                if info.extra or info.comment:
                    failures.append(f"ZIP member {info.filename} has unexpected extra or comment metadata")
                raw = zf.read(info)
                members_data[info.filename] = raw
                unpacked_total += len(raw)
                members_meta[info.filename] = {
                    "size": len(raw),
                    "crc32": f"0x{info.CRC:08x}",
                    "sha256": _sha256_bytes(raw),
                }
    except zipfile.BadZipFile as exc:
        failures.append(f"Invalid ZIP archive: {exc}")

    if unpacked_total > size_budget_bytes:
        failures.append(
            f"Unpacked ZIP payload ({unpacked_total} bytes) exceeds size budget ({size_budget_bytes} bytes)"
        )

    # Audit launchers & README
    for cmd_name, expected_bytes in EXPECTED_LAUNCHERS.items():
        actual_cmd = members_data.get(cmd_name)
        if actual_cmd is None:
            failures.append(f"Missing launcher {cmd_name}")
        elif actual_cmd != expected_bytes:
            failures.append(f"Launcher {cmd_name} violates exact deterministic ASCII CRLF contract")

    readme_bytes = members_data.get("README.txt")
    if readme_bytes is None:
        failures.append("Missing README.txt")
    else:
        try:
            readme_text = readme_bytes.decode("utf-8")
        except UnicodeDecodeError:
            failures.append("README.txt is not valid UTF-8")
            readme_text = ""
        if b"\n" in readme_bytes.replace(b"\r\n", b""):
            failures.append("README.txt is not consistently CRLF")
        for marker in README_REQUIRED_MARKERS:
            if marker not in readme_text:
                failures.append(f"README.txt missing required disclosure: {marker!r}")
        failures.extend(_scan_text("README.txt", readme_text))

    # Audit Godot-notices.json
    notices_bytes = members_data.get("Godot-notices.json")
    if notices_bytes is None:
        notices_report = {"ok": False, "findings": ["Missing Godot-notices.json"]}
        failures.append("Missing Godot-notices.json")
    else:
        notices_report = audit_notices(notices_bytes)
        if not notices_report["ok"]:
            failures.extend(notices_report["findings"])
        failures.extend(_scan_text("Godot-notices.json", notices_bytes.decode("utf-8", errors="ignore"),
                                   include_contamination=False))

    # Audit provenance.json
    prov_bytes = members_data.get("provenance.json")
    prov_data = {}
    rights_report = {
        "assets_license": None,
        "project_noassertion_records": [],
        "third_party_noassertion_count": 0,
        "repo_root_license_present": None,
    }
    if prov_bytes is None:
        failures.append("Missing provenance.json")
    else:
        failures.extend(_scan_text("provenance.json", prov_bytes.decode("utf-8", errors="ignore")))
        try:
            prov_data = json.loads(prov_bytes.decode("utf-8"))
        except (UnicodeDecodeError, json.JSONDecodeError) as exc:
            failures.append(f"Invalid provenance.json: {exc}")

    if prov_data:
        expected_payloads = prov_data.get("payload_sha256", {})
        other_members = EXPECTED_ZIP_MEMBERS - {"provenance.json"}
        if set(expected_payloads) != other_members:
            failures.append("provenance.json payload_sha256 keys do not match shipped ZIP members")
        for member in sorted(other_members):
            if member in members_meta and expected_payloads.get(member) != members_meta[member]["sha256"]:
                failures.append(f"provenance.json payload_sha256 mismatch for {member}")

        # Verify engine binary pin against build-lock.json
        lock_engine = lock.get("engine", {})
        expected_exe_sha = lock_engine.get("binaries_sha256", {}).get("windows_release_x86_64.exe")
        if expected_exe_sha and members_meta.get("CivicPulse.exe", {}).get("sha256") != expected_exe_sha:
            failures.append("CivicPulse.exe does not match locked windows_release_x86_64.exe SHA-256")
        if lock_engine.get("version") and prov_data.get("engine", {}).get("version") != lock_engine["version"]:
            failures.append("provenance.json engine version does not match contracts/build-lock.json")

        # Verify optional repo source & tooling hashes
        if repo_root is not None:
            repo_root = Path(repo_root)
            for rel, expected_dig in prov_data.get("source_sha256", {}).items():
                src_path = repo_root / rel
                if not src_path.is_file() or _sha256_file(src_path) != expected_dig:
                    failures.append(f"Repository source hash mismatch for {rel}")
            for rel, expected_dig in prov_data.get("tooling_sha256", {}).items():
                tool_path = repo_root / rel
                if not tool_path.is_file() or _sha256_file(tool_path) != expected_dig:
                    failures.append(f"Repository tooling hash mismatch for {rel}")
            has_root_license = any((repo_root / name).is_file() for name in ("LICENSE", "LICENSE.md", "LICENSE.txt"))
            rights_report["repo_root_license_present"] = has_root_license
            if not has_root_license:
                release_blockers.append("Repository root LICENSE file is missing")

        # Rights / NOASSERTION reporting (never fabricate commercial clearance)
        assets = prov_data.get("assets", {})
        assets_lic = assets.get("license")
        rights_report["assets_license"] = assets_lic
        if assets_lic == "NOASSERTION" or not assets_lic:
            records = assets.get("records", [])
            rights_report["project_noassertion_records"] = [r.get("recipe", r.get("id")) for r in records]
            release_blockers.append(
                f"Project procedural assets carry license={assets_lic!r} "
                f"({len(records)} recipes) — blocks commercial distribution until owner grants explicit license"
            )
        scope_str = str(prov_data.get("scope", ""))
        if "No release or redistribution" in scope_str or "Private" in scope_str:
            release_blockers.append(f"Package provenance scope restricts distribution: {scope_str}")

    # Audit CivicPulse.pck
    pck_report = {}
    pck_bytes = members_data.get("CivicPulse.pck")
    if pck_bytes is None:
        failures.append("Missing CivicPulse.pck")
    else:
        try:
            parsed_pck = parse_pck(pck_bytes)
            pck_report = _reconcile_pck(parsed_pck, prov_data.get("source_sha256", {}), failures)
        except ValueError as exc:
            failures.append(f"CivicPulse.pck parse/integrity error: {exc}")

    # Check third-party NOASSERTION count explicitly from notices findings
    third_party_noassertion = sum(
        1 for f in notices_report.get("findings", []) if "noassertion" in f.lower()
    )
    rights_report["third_party_noassertion_count"] = third_party_noassertion

    engineering_ok = len(failures) == 0
    commercial_ok = engineering_ok and len(release_blockers) == 0
    return {
        "engineering_audit_passed": engineering_ok,
        "commercial_release_cleared": commercial_ok,
        "failures": failures,
        "release_blockers": release_blockers,
        "zip": {
            "filename": zip_path.name,
            "sha256": actual_zip_sha,
            "zip_size_bytes": zip_size,
            "unpacked_size_bytes": unpacked_total,
            "budget_mib_bytes": size_budget_bytes,
            "budget_decimal_bytes": DECIMAL_BUDGET_BYTES,
            "within_budget": unpacked_total <= size_budget_bytes,
            "members": members_meta,
        },
        "pck": pck_report,
        "notices": notices_report,
        "provenance": {
            "scope": prov_data.get("scope"),
            "source_count": len(prov_data.get("source_sha256", {})),
            "tooling_count": len(prov_data.get("tooling_sha256", {})),
            "engine_version": prov_data.get("engine", {}).get("version"),
        },
        "rights": rights_report,
    }


def _repo_files(repo_root: Path) -> list[str]:
    if (repo_root / ".git").exists():
        out = subprocess.check_output(
            ["git", "-C", str(repo_root), "ls-files", "--cached", "--others", "--exclude-standard"],
            text=True,
            encoding="utf-8",
        )
        return [line for line in out.splitlines() if line and (repo_root / line).is_file()]
    files = []
    for path in sorted(repo_root.rglob("*")):
        if not path.is_file():
            continue
        rel_parts = path.relative_to(repo_root).parts
        if any(part in (".git", "__pycache__", ".godot") for part in rel_parts):
            continue
        files.append(path.relative_to(repo_root).as_posix())
    return files


def audit_repo(repo_root: Path) -> dict:
    """Audit repository files for secrets, personal paths, media, contamination, and root LICENSE."""
    repo_root = Path(repo_root).resolve()
    files = _repo_files(repo_root)
    failures: list[str] = []
    release_blockers: list[str] = []
    reference_mentions = collections.defaultdict(list)

    root_license_present = any((repo_root / name).is_file() for name in ("LICENSE", "LICENSE.md", "LICENSE.txt"))
    if not root_license_present:
        release_blockers.append("Repository root LICENSE file is missing")

    for rel in files:
        path = repo_root / rel
        in_shipped_tree = rel.startswith(("game/", "lab/"))
        ext = path.suffix.lower()
        if in_shipped_tree and ext in FORBIDDEN_MEDIA_EXTS:
            failures.append(f"Shipped source tree contains external binary/media file: {rel}")

        raw = path.read_bytes()
        text = raw.decode("utf-8", errors="ignore")
        # Personal paths and secrets are disallowed EVERYWHERE in the repository.
        failures.extend(_scan_text(rel, text, include_contamination=False))

        if ext == ".zip":
            try:
                with zipfile.ZipFile(path, "r") as nested_zf:
                    for member in nested_zf.namelist():
                        m_text = nested_zf.read(member).decode("utf-8", errors="ignore")
                        failures.extend(_scan_text(f"{rel}:{member}", m_text, include_contamination=False))
            except zipfile.BadZipFile as exc:
                failures.append(f"Corrupt ZIP archive in repository: {rel} ({exc})")

        # Contamination markers are strictly forbidden in shipped source trees (game/, lab/),
        # while documentation/research/audit references are inventoried separately.
        for kind in ("earth_online", "odbl_dataset", "legacy_ss_repo"):
            if SCAN_PATTERNS[kind].search(text):
                if in_shipped_tree:
                    failures.append(f"Shipped source tree {rel} matched disallowed {kind} marker")
                else:
                    reference_mentions[kind].append(rel)

    return {
        "ok": len(failures) == 0,
        "scanned_file_count": len(files),
        "root_license_present": root_license_present,
        "failures": failures,
        "release_blockers": release_blockers,
        "reference_mentions": {k: sorted(v) for k, v in sorted(reference_mentions.items())},
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--zip", type=Path, help="Built CivicPulse-Windows-x64.zip to audit")
    parser.add_argument("--repo", type=Path, help="Repository root to verify against provenance and scan")
    parser.add_argument("--build-lock", type=Path, help="Path to contracts/build-lock.json")
    parser.add_argument("--expected-sha256", help="Expected SHA-256 hex digest of the ZIP archive")
    parser.add_argument("--size-budget-bytes", type=int, default=DEFAULT_BUDGET_BYTES,
                        help="Maximum unpacked payload size in bytes (default: 200 MiB)")
    parser.add_argument("--json", type=Path, dest="json_out", help="Optional path to write structured JSON report")
    parser.add_argument("--require-commercial-clearance", action="store_true",
                        help="Exit non-zero if NOASSERTION or release blockers remain unresolved")
    args = parser.parse_args(argv)

    if not args.zip and not args.repo:
        parser.error("Provide --zip, --repo, or both")

    lock = json.loads(args.build_lock.read_text(encoding="utf-8")) if args.build_lock else None
    result = {}
    engineering_ok = True
    commercial_ok = True

    if args.zip:
        zip_report = audit_zip(
            args.zip,
            build_lock=lock,
            expected_zip_sha256=args.expected_sha256,
            repo_root=args.repo,
            size_budget_bytes=args.size_budget_bytes,
        )
        result.update(zip_report)
        engineering_ok = engineering_ok and zip_report["engineering_audit_passed"]
        commercial_ok = commercial_ok and zip_report["commercial_release_cleared"]

    if args.repo:
        repo_report = audit_repo(args.repo)
        result["repo"] = repo_report
        engineering_ok = engineering_ok and repo_report["ok"]
        if not repo_report["ok"] or repo_report["release_blockers"]:
            commercial_ok = False
        result["engineering_audit_passed"] = engineering_ok
        result["commercial_release_cleared"] = commercial_ok

    if args.json_out:
        args.json_out.parent.mkdir(parents=True, exist_ok=True)
        args.json_out.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n", encoding="utf-8")

    status = "PASS" if engineering_ok else "FAIL"
    print(f"{status} engineering audit | commercial_release_cleared={commercial_ok}")
    for failure in result.get("failures", []):
        print("FAIL:", failure)
    for failure in result.get("repo", {}).get("failures", []):
        print("FAIL:", failure)
    for blocker in result.get("release_blockers", []):
        print("BLOCKER:", blocker)

    if not engineering_ok:
        return 1
    if args.require_commercial_clearance and not commercial_ok:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
