"""Automated A16/A17/A18 provenance, rights, notice, archive, and PCK audit."""
import argparse
import collections
import hashlib
import json
import os
from pathlib import Path
import re
import stat
import struct
import subprocess
import sys
import zipfile
import zlib

_UNSET = object()
ROOT = Path(__file__).resolve().parents[1]
EXPECTED_ZIP_MEMBERS = frozenset({
    "Civic Seam.cmd",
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
    "Civic Seam.cmd": b'@echo off\r\nsetlocal DisableDelayedExpansion\r\n"%~dp0CivicPulse.exe" -- --civic-seam\r\n',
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
RELEASE_README_REQUIRED_MARKERS = (
    "Windows x64 Offline Release",
    "%APPDATA%\\ultimate-encounter-test\\ultimate-v3",
    "provenance.json",
    "Godot-notices.json",
)
SIGNING_RECEIPT_SCHEMA = "uss-signing-receipt-v1"
HTTPS_URL_RE = re.compile(r"^https://[A-Za-z0-9._-]+(?::[0-9]+)?(?:/[A-Za-z0-9._~:/?#\[\]@()*+,=-]*)?$")
REDACTED_THUMBPRINT_RE = re.compile(r"^sha(?:1|256):\.\.\.[0-9A-F]{8}$")

SCAN_PATTERNS = {
    "personal_path": re.compile(
        r"(?i)(?:[A-Z]:\\{1,2}Users\\{1,2}|[A-Z]:/Users/|/mnt/[a-z]/Users/|"
        r"(?<![A-Za-z0-9_.-])/(?:home|Users)/[A-Za-z0-9_.-]+(?:/|$|[\s\"'`,;:\)\]]))"
    ),
    "secret_token": re.compile(
        r"(?:gh[pousr]_[A-Za-z0-9_]{20,}|github_pat_[A-Za-z0-9_]{20,}|"
        r"(?:AKIA|ASIA)[0-9A-Z]{16}|"
        r"-----BEGIN (?:(?:RSA |EC |DSA |OPENSSH |ENCRYPTED )?PRIVATE KEY|PGP PRIVATE KEY BLOCK)-----|"
        r"xox[baprs]-[A-Za-z0-9-]{10,}|"
        r"sk-(?:proj-|ant-|live-|test-)?[A-Za-z0-9_-]{20,})"
    ),
    "earth_online": re.compile(
        r"(?i)\b(?:eo-data|eo-render|eo-kit|eo-street|eo-streetscape|eo-look|eo-sky|eo-water|"
        r"eo-sim|eo-agents|eo-props|eo-world|earthonline|duolahypercho)\b"
    ),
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
# Media outside the shipped trees (game/, lab/) is admitted only through an approved rights
# record in the media register. Quarantined digests must never reappear under any path.
REGISTERED_MEDIA_EXTS = FORBIDDEN_MEDIA_EXTS | frozenset({".mp4", ".webm", ".mov", ".mkv", ".gif", ".avi"})
MEDIA_REGISTER_REL = "art/media-register.json"
MEDIA_REGISTER_SCHEMA = "uss-media-register-v1"
FORBIDDEN_KEY_EXTS = frozenset({
    ".pfx", ".p12", ".pem", ".key", ".p8", ".jks", ".keystore",
})
ROOT_LICENSE_FILENAMES = ("LICENSE", "LICENSE.md", "LICENSE.txt")

PCK_MAGIC = b"GDPC"
PACK_FLAG_ENCRYPTED_DIR = 0x1
PACK_FLAG_REL_FILEBASE = 0x2
SAFE_EXPORTED_SCENE_RE = re.compile(r"^\.godot/exported/[0-9]+/export-[a-f0-9]+-main\.scn$")
HEX_SHA256_RE = re.compile(r"^[0-9a-f]{64}$")
DRIVE_PREFIX_RE = re.compile(r"^[A-Za-z]:")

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
APPROVED_PROJECT_LICENSES = frozenset({
    "mit",
    "expat",
    "apache-2.0",
    "bsd-2-clause",
    "bsd-3-clause",
    "isc",
    "licenseref-zerostate-commercial",
    "zero-state-commercial",
})
RESTRICTIVE_SCOPE_MARKERS = (
    "private",
    "no release",
    "no redistribution",
    "engineering review only",
    "review only",
    "pending",
    "internal only",
    "unapproved",
    "not for release",
    "local only",
)


def _validate_rel_path(rel: str, label: str) -> str | None:
    """Return an error string if rel is not a clean POSIX relative path, else None."""
    if not isinstance(rel, str) or not rel:
        return f"{label} contains empty or non-string path"
    if "\x00" in rel or "\\" in rel or rel.startswith("/") or DRIVE_PREFIX_RE.match(rel):
        return f"{label} contains unsafe path: {rel!r}"
    parts = rel.split("/")
    if any(part in ("", ".", "..") for part in parts):
        return f"{label} contains path traversal or empty segment: {rel!r}"
    return None


def _resolve_repo_file(repo_root: Path, rel: str, label: str) -> tuple[Path | None, str | None]:
    """Validate rel and resolve it strictly inside repo_root without following symlinks."""
    err = _validate_rel_path(rel, label)
    if err:
        return None, err
    resolved_root = repo_root.resolve()
    current = repo_root
    for part in rel.split("/"):
        current = current / part
        if current.is_symlink():
            return None, f"{label} symlink rejected: {rel}"
    try:
        st = current.lstat()
    except OSError:
        return None, f"{label} missing file: {rel}"
    if stat.S_ISLNK(st.st_mode) or not stat.S_ISREG(st.st_mode):
        return None, f"{label} is not a regular file: {rel}"
    try:
        resolved = current.resolve(strict=True)
    except OSError:
        return None, f"{label} failed to resolve: {rel}"
    if not resolved.is_relative_to(resolved_root):
        return None, f"{label} resolves outside repository root: {rel}"
    return current, None


def _has_root_license(repo_root: Path) -> bool:
    for name in ROOT_LICENSE_FILENAMES:
        candidate = repo_root / name
        if candidate.is_symlink():
            continue
        try:
            st = candidate.lstat()
            if stat.S_ISREG(st.st_mode) and st.st_size > 0:
                return True
        except OSError:
            continue
    return False


def parse_pck(data: bytes) -> dict:
    """Parse a Godot 4 PCK binary (format v2/v3/v4), verify MD5s, bounds, and zero unindexed gaps."""
    if len(data) < 96 or data[:4] != PCK_MAGIC:
        raise ValueError("Invalid Godot PCK header or magic")
    fmt_ver, major, minor, patch, flags = struct.unpack_from("<5I", data, 4)
    if fmt_ver not in (2, 3, 4):
        raise ValueError(f"Unsupported Godot PCK format version: {fmt_ver}")
    if flags & ~PACK_FLAG_REL_FILEBASE:
        raise ValueError(f"Unsupported or encrypted PCK header flags: 0x{flags:x}")
    if fmt_ver == 2:
        (file_base,) = struct.unpack_from("<Q", data, 24)
        dir_offset = 96
        if any(data[32:96]):
            raise ValueError("Non-zero bytes in PCK v2 reserved header region")
        if dir_offset + 4 > len(data) or file_base < dir_offset or file_base > len(data):
            raise ValueError("Invalid PCK v2 header bounds")
        payload_limit = len(data)
    else:
        if len(data) < 112:
            raise ValueError("Truncated Godot PCK v3/v4 header")
        file_base, dir_offset = struct.unpack_from("<2Q", data, 24)
        if any(data[40:112]):
            raise ValueError("Non-zero bytes in PCK v3/v4 reserved header region")
        if file_base < 112 or dir_offset < file_base or dir_offset + 4 > len(data):
            raise ValueError("Invalid PCK v3/v4 header offsets")
        if any(data[112:file_base]):
            raise ValueError("Non-zero smuggled bytes between PCK header and file_base")
        payload_limit = dir_offset

    pos = dir_offset
    (file_count,) = struct.unpack_from("<I", data, pos)
    pos += 4
    entries = []
    seen_paths = set()
    spans = []

    for _ in range(file_count):
        if pos + 4 > len(data):
            raise ValueError("Truncated PCK file table entry length")
        (path_len,) = struct.unpack_from("<I", data, pos)
        pos += 4
        if path_len == 0 or pos + path_len + 36 > len(data):
            raise ValueError("Truncated PCK file table entry metadata")
        raw_path = data[pos : pos + path_len]
        pos += path_len
        stripped = raw_path.rstrip(b"\x00")
        if b"\x00" in stripped:
            raise ValueError("PCK entry path contains embedded NUL byte")
        try:
            path_str = stripped.decode("utf-8")
        except UnicodeDecodeError as exc:
            raise ValueError(f"Invalid UTF-8 in PCK entry path: {exc}") from exc
        path_err = _validate_rel_path(path_str, "PCK entry")
        if path_err:
            raise ValueError(path_err)
        if path_str in seen_paths:
            raise ValueError(f"Duplicate PCK entry path: {path_str!r}")
        seen_paths.add(path_str)
        offset, size = struct.unpack_from("<2Q", data, pos)
        pos += 16
        expected_md5 = data[pos : pos + 16]
        pos += 16
        (entry_flags,) = struct.unpack_from("<I", data, pos)
        pos += 4
        if entry_flags != 0:
            raise ValueError(f"Unsupported non-zero PCK entry flags (0x{entry_flags:x}) for {path_str}")
        abs_offset = file_base + offset if (flags & PACK_FLAG_REL_FILEBASE) else offset
        if abs_offset < file_base or abs_offset + size > payload_limit:
            raise ValueError(f"Out-of-bounds PCK payload for {path_str}")
        payload = data[abs_offset : abs_offset + size]
        actual_md5 = hashlib.md5(payload).digest()
        if actual_md5 != expected_md5:
            raise ValueError(f"MD5 mismatch inside PCK for {path_str}")
        spans.append((abs_offset, abs_offset + size, path_str))
        entries.append({
            "path": path_str,
            "offset": abs_offset,
            "size": size,
            "md5": actual_md5.hex(),
            "sha256": hashlib.sha256(payload).hexdigest(),
            "flags": entry_flags,
            "data": payload,
        })

    if fmt_ver == 2:
        if pos > file_base:
            raise ValueError("PCK v2 directory overlaps file_base payload region")
        if any(data[pos:file_base]):
            raise ValueError("Non-zero smuggled bytes between PCK v2 directory and file_base")
    elif pos != len(data):
        raise ValueError(f"Unexpected trailing bytes after PCK directory: {len(data) - pos}")

    # Verify zero overlapping payloads and zero non-zero smuggled bytes in unindexed gaps.
    spans.sort()
    cursor = file_base
    for start, end, path_str in spans:
        if start < cursor:
            raise ValueError(f"Overlapping PCK payload region for {path_str}")
        if start > cursor and any(data[cursor:start]):
            raise ValueError(f"Non-zero smuggled bytes in unindexed PCK gap before {path_str}")
        cursor = end
    if cursor < payload_limit and any(data[cursor:payload_limit]):
        raise ValueError("Non-zero smuggled bytes in trailing unindexed PCK gap")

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
    empty = {
        "ok": False, "component_count": 0, "part_count": 0, "license_text_count": 0,
        "license_counts": {}, "family_counts": {}, "weak_copyleft": [],
    }
    try:
        data = json.loads(raw.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        return empty | {"findings": [f"Invalid Godot-notices.json: {exc}"]}
    if not isinstance(data, dict):
        return empty | {"findings": ["Godot-notices.json top-level JSON value must be an object"]}

    findings = []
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
        if not isinstance(lic_key, str) or not isinstance(lic_text, str) or not lic_text.strip():
            findings.append(f"Godot-notices.json has empty or invalid license text for {lic_key!r}")
            continue
        if DISALLOWED_LICENSE_RE.search(lic_key) or lic_key not in AUDITED_NOTICE_FAMILIES:
            findings.append(f"Godot-notices.json contains disallowed or unaudited license key: {lic_key!r}")

    license_counts = collections.Counter()
    family_counts = collections.Counter()
    weak_copyleft = []
    part_count = 0

    for comp in components:
        name = comp.get("name") if isinstance(comp, dict) else None
        parts = comp.get("parts") if isinstance(comp, dict) else None
        if not isinstance(name, str) or not name or not isinstance(parts, list) or not parts:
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
        if SCAN_PATTERNS[kind].search(text):
            issues.append(f"{label} matched disallowed {kind} pattern")
    return issues


def _read_zip_member_bounded(zf: zipfile.ZipFile, info: zipfile.ZipInfo, max_bytes: int) -> tuple[bytes | None, str | None]:
    """Read a ZIP member incrementally enforcing encryption, budget, and CRC32 checks."""
    if info.flag_bits & 0x1:
        return None, f"ZIP member {info.filename} is encrypted"
    if max_bytes < 0 or info.file_size > max_bytes:
        return None, (
            f"ZIP member {info.filename} declared size ({info.file_size} bytes) "
            f"exceeds remaining budget ({max_bytes} bytes)"
        )
    buf = bytearray()
    crc = 0
    try:
        with zf.open(info, "r") as stream:
            while True:
                to_read = min(65536, (max_bytes - len(buf)) + 1)
                chunk = stream.read(to_read)
                if not chunk:
                    break
                if len(buf) + len(chunk) > max_bytes:
                    return None, f"ZIP member {info.filename} decompressed payload exceeds size budget"
                if len(buf) + len(chunk) > info.file_size:
                    return None, f"ZIP member {info.filename} decompressed size exceeds declared header size"
                buf.extend(chunk)
                crc = zlib.crc32(chunk, crc)
    except (zipfile.BadZipFile, RuntimeError, zlib.error, EOFError, OSError) as exc:
        return None, f"ZIP member {info.filename} failed safe extraction/CRC check: {exc}"
    if (crc & 0xFFFFFFFF) != info.CRC:
        return None, f"ZIP CRC verification failed on member: {info.filename}"
    return bytes(buf), None


def _reconcile_pck(
    parsed_pck: dict,
    source_sha256: dict[str, str],
    failures: list[str],
    *,
    expected_engine_version: str | None = None,
    studio: bool = False,
) -> dict:
    scene = "sdk/studio/studio.tscn" if studio else "lab/relay/main.tscn"
    scene_pattern = re.compile(r"^\.godot/exported/[0-9]+/export-[a-f0-9]+-studio\.scn$") if studio else SAFE_EXPORTED_SCENE_RE
    project = "sdk/studio/project.godot" if studio else "lab/encounter/project.godot"
    pck_ver = parsed_pck["godot_version"]
    if expected_engine_version:
        if expected_engine_version != pck_ver and not expected_engine_version.startswith(pck_ver + "."):
            failures.append(
                f"PCK Godot version ({pck_ver}) does not match build-lock engine version ({expected_engine_version})"
            )

    staged_to_src = {}
    expected_shaders = set()
    for rel, digest in source_sha256.items():
        aliases = {"lab/encounter/runner.gd": "courier.gd", "lab/corridor/courier.gd": "sdk_courier.gd",
                   "sdk/runtime/sdk_silent.gd": "score.gd", "lab/corridor/courier.gd.uid": "sdk_courier.gd.uid"}
        staged_name = aliases.get(rel, Path(rel).name)
        if staged_name in staged_to_src:
            failures.append(f"Ambiguous staged name: {staged_name}")
        staged_to_src[staged_name] = (rel, digest)
        if rel.endswith(".gdshader"):
            expected_shaders.add(staged_name)

    categories = collections.Counter()
    gdc_stems = set()
    remap_stems = set()
    observed_shaders = set()
    scene_remaps = set()
    exported_scenes = set()
    inventory = []

    for entry in parsed_pck["entries"]:
        p = entry["path"]
        data = entry["data"]
        sha = entry["sha256"]
        ext = Path(p).suffix.lower()
        if ext in FORBIDDEN_KEY_EXTS:
            failures.append(f"PCK contains disallowed signing/key file: {p}")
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
                observed_shaders.add(p)
                if sha != expected_dig:
                    failures.append(f"Shader SHA-256 mismatch inside PCK for {p}")
            else:
                failures.append(f"Unmapped shader in PCK: {p}")
        elif p == Path(scene).name + ".remap":
            if scene not in source_sha256:
                failures.append("PCK contains main.tscn.remap without lab/relay/main.tscn in provenance.source_sha256")
            mapped_source = scene
            category = "scene_remap"
            text = data.decode("utf-8", errors="replace")
            m = re.search(r'path="res://([^"]+)"', text)
            if not m or not scene_pattern.fullmatch(m.group(1)):
                failures.append("Malformed or unsafe main.tscn.remap target inside PCK")
            else:
                scene_remaps.add(m.group(1))
        elif scene_pattern.fullmatch(p):
            if scene not in source_sha256:
                failures.append(f"PCK contains exported scene {p} without lab/relay/main.tscn in provenance.source_sha256")
            mapped_source = scene
            category = "compiled_scene"
            exported_scenes.add(p)
        elif p == "project.binary":
            if project not in source_sha256:
                failures.append("PCK contains project.binary without lab/encounter/project.godot in provenance.source_sha256")
            mapped_source = project
            category = "compiled_project"
        elif p == ".godot/uid_cache.bin":
            if not any(rel.endswith(".uid") for rel in source_sha256):
                failures.append("PCK contains .godot/uid_cache.bin without any *.uid entries in provenance.source_sha256")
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
    if categories["compiled_project"] != 1:
        failures.append("PCK missing required project.binary")
    if categories["uid_cache"] != 1:
        failures.append("PCK missing required .godot/uid_cache.bin")
    if categories["class_cache"] != 1:
        failures.append("PCK missing required .godot/global_script_class_cache.cfg")
    if observed_shaders != expected_shaders:
        failures.append(
            f"PCK shaders ({sorted(observed_shaders)}) do not match provenance shaders ({sorted(expected_shaders)})"
        )

    expected_gd_count = sum(1 for rel in source_sha256 if rel.endswith(".gd"))
    if expected_gd_count == 0:
        failures.append("provenance.json source_sha256 contains no .gd scripts")
    if len(gdc_stems) != expected_gd_count:
        failures.append(f"PCK compiled script count ({len(gdc_stems)}) != provenance .gd count ({expected_gd_count})")

    return {
        "format_version": parsed_pck["format_version"],
        "godot_version": pck_ver,
        "entry_count": len(parsed_pck["entries"]),
        "categories": dict(sorted(categories.items())),
        "inventory": inventory,
    }


def _load_default_build_lock() -> dict:
    return json.loads((ROOT / "contracts/build-lock.json").read_text(encoding="utf-8"))


def _validate_build_lock(lock: object, failures: list[str]) -> tuple[str | None, str | None]:
    if not isinstance(lock, dict):
        failures.append("build-lock must be a JSON object")
        return None, None
    engine = lock.get("engine")
    if not isinstance(engine, dict):
        failures.append("build-lock missing 'engine' object")
        return None, None
    version = engine.get("version")
    if not isinstance(version, str) or not version.strip():
        failures.append("build-lock missing non-empty engine.version")
        version = None
    binaries = engine.get("binaries_sha256")
    exe_sha = binaries.get("windows_release_x86_64.exe") if isinstance(binaries, dict) else None
    if not isinstance(exe_sha, str) or not HEX_SHA256_RE.fullmatch(exe_sha.lower()):
        failures.append("build-lock missing valid engine.binaries_sha256['windows_release_x86_64.exe']")
        exe_sha = None
    else:
        exe_sha = exe_sha.lower()
    return version, exe_sha


def _check_restrictive_text(field_name: str, value: object, failures: list[str], release_blockers: list[str]) -> None:
    if not isinstance(value, str):
        msg = f"provenance.json {field_name} must be a string (got {type(value).__name__})"
        failures.append(msg)
        release_blockers.append(msg)
        return
    if not value.strip():
        release_blockers.append(f"provenance.json missing non-empty {field_name}")
        return
    lowered = value.lower()
    if any(marker in lowered for marker in RESTRICTIVE_SCOPE_MARKERS):
        release_blockers.append(f"Package provenance {field_name} restricts distribution: {value}")


def _validate_signing_receipt(
    signing_receipt: object,
    lock_exe_sha: str | None,
    actual_exe_sha: str,
    failures: list[str],
) -> bool:
    if not isinstance(signing_receipt, dict):
        failures.append("Signing receipt must be a JSON object")
        return False
    if not lock_exe_sha:
        failures.append("Cannot validate signing receipt without valid build-lock windows_release_x86_64.exe SHA-256")
        return False
    scan_issues = _scan_text("signing_receipt", json.dumps(signing_receipt, sort_keys=True))
    if scan_issues:
        failures.extend(scan_issues)
        return False
    if signing_receipt.get("schema") != SIGNING_RECEIPT_SCHEMA:
        failures.append(f"Signing receipt schema mismatch: expected {SIGNING_RECEIPT_SCHEMA!r}")
        return False
    if signing_receipt.get("target_filename") != "CivicPulse.exe":
        failures.append("Signing receipt target_filename must be 'CivicPulse.exe'")
        return False
    if signing_receipt.get("dry_run") is not False:
        failures.append("Dry-run signing receipt cannot certify a signed executable")
        return False
    verify_only = signing_receipt.get("verify_only")
    if not isinstance(verify_only, bool):
        failures.append("Signing receipt verify_only must be a boolean")
        return False
    if not verify_only and signing_receipt.get("signtool_sign_ok") is not True:
        failures.append("Signing receipt signtool_sign_ok must be true for signing receipts")
        return False
    if signing_receipt.get("verified") is not True or signing_receipt.get("signtool_verify_ok") is not True:
        failures.append("Signing receipt is not verified by signtool verify /pa")
        return False
    redacted_tp = signing_receipt.get("certificate_thumbprint_redacted")
    if verify_only:
        if redacted_tp is not None and (not isinstance(redacted_tp, str) or not REDACTED_THUMBPRINT_RE.fullmatch(redacted_tp)):
            failures.append("Signing receipt certificate_thumbprint_redacted has invalid format")
            return False
    else:
        if not isinstance(redacted_tp, str) or not REDACTED_THUMBPRINT_RE.fullmatch(redacted_tp):
            failures.append("Signing receipt certificate_thumbprint_redacted must be redacted (sha1:...XXXXXXXX)")
            return False
    unsigned_sha = signing_receipt.get("unsigned_sha256")
    signed_sha = signing_receipt.get("signed_sha256")
    ts_url = signing_receipt.get("timestamp_url")
    if not isinstance(unsigned_sha, str) or not HEX_SHA256_RE.fullmatch(unsigned_sha.lower()):
        failures.append("Signing receipt missing valid unsigned_sha256")
        return False
    if not isinstance(signed_sha, str) or not HEX_SHA256_RE.fullmatch(signed_sha.lower()):
        failures.append("Signing receipt missing valid signed_sha256")
        return False
    if not isinstance(ts_url, str) or not HTTPS_URL_RE.fullmatch(ts_url):
        failures.append("Signing receipt missing valid https:// timestamp_url")
        return False
    if unsigned_sha.lower() != lock_exe_sha:
        failures.append("Signing receipt unsigned_sha256 does not match locked windows_release_x86_64.exe")
        return False
    if signed_sha.lower() == unsigned_sha.lower():
        failures.append("Signing receipt signed_sha256 is identical to unsigned template (binary unsigned)")
        return False
    if actual_exe_sha != signed_sha.lower():
        failures.append("CivicPulse.exe SHA-256 does not match signing receipt signed_sha256")
        return False
    return True


def audit_zip(
    zip_path: Path,
    *,
    build_lock: object = _UNSET,
    expected_zip_sha256: str | None = None,
    repo_root: Path | None = None,
    size_budget_bytes: int = DEFAULT_BUDGET_BYTES,
    signing_receipt: object = None,
) -> dict:
    """Enforce A16/A17 invariants against a built CivicPulse-Windows-x64.zip."""
    zip_path = Path(zip_path)
    lock = _load_default_build_lock() if build_lock is _UNSET else build_lock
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

    lock_version, lock_exe_sha = _validate_build_lock(lock, failures)

    actual_zip_sha = _sha256_file(zip_path)
    zip_size = zip_path.stat().st_size
    if expected_zip_sha256 is not None and actual_zip_sha != expected_zip_sha256.lower():
        failures.append(f"ZIP SHA-256 mismatch: expected {expected_zip_sha256.lower()}, got {actual_zip_sha}")

    members_data: dict[str, bytes] = {}
    members_meta: dict[str, dict] = {}
    unpacked_total = 0

    try:
        with zipfile.ZipFile(zip_path, "r") as zf:
            if zf.comment:
                failures.append("ZIP archive has unexpected non-empty comment")
            infos = zf.infolist()
            names = [i.filename for i in infos]
            for name in names:
                err = _validate_rel_path(name, "ZIP member")
                if err:
                    failures.append(f"ZIP slip / unsafe path member detected: {name!r}")
                if Path(name).suffix.lower() in FORBIDDEN_KEY_EXTS:
                    failures.append(f"ZIP contains disallowed signing/key file: {name!r}")
            if len(names) != len(set(names)):
                failures.append("ZIP archive contains duplicate member names")
            if names != sorted(EXPECTED_ZIP_MEMBERS):
                failures.append(f"ZIP member allowlist/order mismatch: got {names}")
            if infos and infos[0].header_offset != 0:
                failures.append(f"Unexpected leading bytes before first ZIP entry: {infos[0].header_offset}")

            declared_total = sum(i.file_size for i in infos)
            if declared_total > size_budget_bytes:
                failures.append(
                    f"Declared unpacked ZIP payload ({declared_total} bytes) exceeds size budget ({size_budget_bytes} bytes)"
                )

            remaining_budget = size_budget_bytes
            for info in infos:
                if info.compress_type != zipfile.ZIP_STORED:
                    failures.append(f"ZIP member {info.filename} must use ZIP_STORED (got {info.compress_type})")
                if info.date_time != (1980, 1, 1, 0, 0, 0):
                    failures.append(f"ZIP member {info.filename} has non-deterministic timestamp {info.date_time}")
                if info.create_system != 3 or info.external_attr != (0o100644 << 16):
                    failures.append(f"ZIP member {info.filename} has unexpected system/attr metadata")
                if info.extra or info.comment:
                    failures.append(f"ZIP member {info.filename} has unexpected extra or comment metadata")
                raw, read_err = _read_zip_member_bounded(zf, info, remaining_budget)
                if read_err is not None:
                    failures.append(read_err)
                    continue
                assert raw is not None
                remaining_budget -= len(raw)
                members_data[info.filename] = raw
                unpacked_total += len(raw)
                members_meta[info.filename] = {
                    "size": len(raw),
                    "crc32": f"0x{info.CRC:08x}",
                    "sha256": _sha256_bytes(raw),
                }
    except (zipfile.BadZipFile, RuntimeError, zlib.error, EOFError, OSError) as exc:
        failures.append(f"Invalid or unreadable ZIP archive: {exc}")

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
    readme_text = ""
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
        is_release_readme = "Windows x64 Offline Release" in readme_text
        required_markers = RELEASE_README_REQUIRED_MARKERS if is_release_readme else README_REQUIRED_MARKERS
        for marker in required_markers:
            if marker not in readme_text:
                failures.append(f"README.txt missing required disclosure: {marker!r}")
        if is_release_readme:
            lowered_readme = readme_text.lower()
            if (
                "local engineering review only" in lowered_readme
                or "keep this unsigned" in lowered_readme
                or any(marker in lowered_readme for marker in RESTRICTIVE_SCOPE_MARKERS)
            ):
                failures.append("Release README.txt contains private or restrictive engineering notice")
                release_blockers.append("Release README.txt contains private or restrictive engineering notice")
        else:
            release_blockers.append("README.txt carries private engineering review notice")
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

    # Always verify CivicPulse.exe against build-lock (or a verified Authenticode signing receipt).
    authenticode_signed = False
    if "CivicPulse.exe" not in members_meta:
        failures.append("Missing CivicPulse.exe")
    elif signing_receipt is not None:
        authenticode_signed = _validate_signing_receipt(
            signing_receipt, lock_exe_sha, members_meta["CivicPulse.exe"]["sha256"], failures
        )
    elif lock_exe_sha and members_meta["CivicPulse.exe"]["sha256"] != lock_exe_sha:
        failures.append("CivicPulse.exe does not match locked windows_release_x86_64.exe SHA-256")

    # Audit provenance.json
    prov_bytes = members_data.get("provenance.json")
    prov_data: dict | None = None
    rights_report = {
        "assets_license": None,
        "engine_license": None,
        "project_noassertion_records": [],
        "third_party_noassertion_count": 0,
        "repo_root_license_present": None,
        "authenticode_signed": authenticode_signed,
    }
    if prov_bytes is None:
        failures.append("Missing provenance.json")
        release_blockers.append("provenance.json missing")
    else:
        failures.extend(_scan_text("provenance.json", prov_bytes.decode("utf-8", errors="ignore")))
        try:
            parsed_prov = json.loads(prov_bytes.decode("utf-8"))
        except (UnicodeDecodeError, json.JSONDecodeError) as exc:
            failures.append(f"Invalid provenance.json: {exc}")
            release_blockers.append("provenance.json invalid")
        else:
            if not isinstance(parsed_prov, dict):
                failures.append("provenance.json top-level JSON value must be an object")
                release_blockers.append("provenance.json invalid")
            else:
                prov_data = parsed_prov

    source_sha256: dict[str, str] = {}
    tooling_sha256: dict[str, str] = {}
    engine_meta: dict = {}

    if prov_data is not None:
        expected_payloads = prov_data.get("payload_sha256")
        other_members = EXPECTED_ZIP_MEMBERS - {"provenance.json"}
        if not isinstance(expected_payloads, dict):
            failures.append("provenance.json payload_sha256 must be an object")
        else:
            if set(expected_payloads) != other_members:
                failures.append("provenance.json payload_sha256 keys do not match shipped ZIP members")
            for member in sorted(other_members):
                if member in members_meta and expected_payloads.get(member) != members_meta[member]["sha256"]:
                    failures.append(f"provenance.json payload_sha256 mismatch for {member}")

        raw_engine = prov_data.get("engine")
        if not isinstance(raw_engine, dict):
            failures.append("provenance.json engine must be an object")
        else:
            engine_meta = raw_engine
            eng_lic = engine_meta.get("license")
            rights_report["engine_license"] = eng_lic
            if not isinstance(eng_lic, str) or eng_lic.strip().lower() not in ("mit", "expat"):
                failures.append(f"provenance.json engine.license must be MIT/Expat (got {eng_lic!r})")
            if lock_version and engine_meta.get("version") != lock_version:
                failures.append("provenance.json engine version does not match contracts/build-lock.json")

        raw_sources = prov_data.get("source_sha256")
        if not isinstance(raw_sources, dict) or not raw_sources:
            failures.append("provenance.json source_sha256 must be a non-empty object")
        else:
            for rel, dig in raw_sources.items():
                err = _validate_rel_path(rel, "provenance.source_sha256")
                if err:
                    failures.append(err)
                elif not isinstance(dig, str) or not HEX_SHA256_RE.fullmatch(dig.lower()):
                    failures.append(f"provenance.source_sha256 has invalid digest for {rel}")
                else:
                    source_sha256[rel] = dig.lower()

        raw_tooling = prov_data.get("tooling_sha256")
        if not isinstance(raw_tooling, dict) or not raw_tooling:
            failures.append("provenance.json tooling_sha256 must be a non-empty object")
        else:
            for rel, dig in raw_tooling.items():
                err = _validate_rel_path(rel, "provenance.tooling_sha256")
                if err:
                    failures.append(err)
                elif not isinstance(dig, str) or not HEX_SHA256_RE.fullmatch(dig.lower()):
                    failures.append(f"provenance.tooling_sha256 has invalid digest for {rel}")
                else:
                    tooling_sha256[rel] = dig.lower()

        # Rights / NOASSERTION & restrictive scope gate (strictly fail-closed).
        raw_assets = prov_data.get("assets")
        if not isinstance(raw_assets, dict):
            failures.append("provenance.json assets must be an object")
            release_blockers.append("provenance.json assets metadata missing")
        else:
            assets_lic = raw_assets.get("license")
            rights_report["assets_license"] = assets_lic
            raw_records = raw_assets.get("records")
            records = []
            if not isinstance(raw_records, list) or not raw_records:
                failures.append("provenance.json assets.records must be a non-empty list")
            else:
                for idx, rec in enumerate(raw_records):
                    if not isinstance(rec, dict) or not isinstance(rec.get("recipe"), str) or not rec["recipe"].strip():
                        failures.append(f"provenance.json assets.records[{idx}] must be an object with non-empty 'recipe'")
                    else:
                        records.append(rec)
            if not isinstance(assets_lic, str) or not assets_lic.strip():
                msg = f"Project procedural assets missing non-empty license ({assets_lic!r})"
                failures.append(msg)
                release_blockers.append(msg)
            else:
                lic_norm = assets_lic.strip().lower()
                if lic_norm == "noassertion":
                    rights_report["project_noassertion_records"] = [r["recipe"] for r in records]
                    release_blockers.append(
                        f"Project procedural assets carry license={assets_lic!r} "
                        f"({len(records)} recipes) — blocks commercial distribution until owner grants explicit license"
                    )
                elif DISALLOWED_LICENSE_RE.search(assets_lic) or lic_norm not in APPROVED_PROJECT_LICENSES:
                    msg = f"Project procedural assets carry disallowed or unrecognized license={assets_lic!r}"
                    failures.append(msg)
                    release_blockers.append(msg)

            _check_restrictive_text("assets.scope", raw_assets.get("scope"), failures, release_blockers)
            _check_restrictive_text("assets.decision", raw_assets.get("decision"), failures, release_blockers)

        _check_restrictive_text("scope", prov_data.get("scope"), failures, release_blockers)

    # Always check repo_root source/tooling hashes and root LICENSE (never contingent on provenance.json).
    if repo_root is not None:
        repo_path = Path(repo_root)
        if not repo_path.is_dir():
            failures.append(f"Repository root is not an existing directory: {repo_path.name}")
            release_blockers.append("Repository root LICENSE could not be verified (invalid --repo)")
        else:
            for rel, expected_dig in source_sha256.items():
                resolved_src, err = _resolve_repo_file(repo_path, rel, "provenance.source_sha256")
                if err or resolved_src is None:
                    failures.append(err or f"Repository source invalid for {rel}")
                elif _sha256_file(resolved_src) != expected_dig:
                    failures.append(f"Repository source hash mismatch for {rel}")
            for rel, expected_dig in tooling_sha256.items():
                resolved_tool, err = _resolve_repo_file(repo_path, rel, "provenance.tooling_sha256")
                if err or resolved_tool is None:
                    failures.append(err or f"Repository tooling invalid for {rel}")
                elif _sha256_file(resolved_tool) != expected_dig:
                    failures.append(f"Repository tooling hash mismatch for {rel}")
            has_root_license = _has_root_license(repo_path)
            rights_report["repo_root_license_present"] = has_root_license
            if not has_root_license:
                release_blockers.append("Repository root LICENSE file is missing")
    else:
        release_blockers.append("Repository root LICENSE was not verified (--repo omitted)")

    # Audit CivicPulse.pck
    pck_report = {}
    pck_bytes = members_data.get("CivicPulse.pck")
    if pck_bytes is None:
        failures.append("Missing CivicPulse.pck")
    else:
        try:
            parsed_pck = parse_pck(pck_bytes)
            pck_report = _reconcile_pck(
                parsed_pck,
                source_sha256,
                failures,
                expected_engine_version=lock_version,
            )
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
            "scope": prov_data.get("scope") if prov_data is not None else None,
            "source_count": len(source_sha256),
            "tooling_count": len(tooling_sha256),
            "engine_version": engine_meta.get("version"),
        },
        "rights": rights_report,
    }


def _repo_files(repo_root: Path) -> list[str]:
    if (repo_root / ".git").exists():
        out = subprocess.check_output(
            ["git", "-C", str(repo_root), "ls-files", "-z", "--cached", "--others", "--exclude-standard"],
            text=True,
            encoding="utf-8",
        )
        return [
            entry for entry in out.split("\x00")
            if entry and ((repo_root / entry).is_symlink() or (repo_root / entry).is_file())
        ]
    files = []
    for path in sorted(repo_root.rglob("*")):
        if not (path.is_symlink() or path.is_file()):
            continue
        rel_parts = path.relative_to(repo_root).parts
        if any(part in (".git", "__pycache__", ".godot") for part in rel_parts):
            continue
        files.append(path.relative_to(repo_root).as_posix())
    return files


def _load_media_register(repo_root: Path, failures: list[str]) -> tuple[dict[str, dict], dict[str, str]]:
    """Return approved entries keyed by path and quarantined digests keyed to their record ID."""
    path = repo_root / MEDIA_REGISTER_REL
    if not path.is_file():
        return {}, {}
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, UnicodeDecodeError, json.JSONDecodeError) as exc:
        failures.append(f"{MEDIA_REGISTER_REL} is unreadable or not valid JSON ({exc.__class__.__name__})")
        return {}, {}
    if not isinstance(data, dict) or data.get("schema") != MEDIA_REGISTER_SCHEMA:
        failures.append(f"{MEDIA_REGISTER_REL} must be an object with schema {MEDIA_REGISTER_SCHEMA}")
        return {}, {}
    entries: dict[str, dict] = {}
    raw_entries = data.get("entries", [])
    if not isinstance(raw_entries, list):
        failures.append(f"{MEDIA_REGISTER_REL} entries must be a list")
        raw_entries = []
    for row in raw_entries:
        rel = row.get("path") if isinstance(row, dict) else None
        if not isinstance(rel, str) or _validate_rel_path(rel, "media register path"):
            failures.append(f"{MEDIA_REGISTER_REL} has an entry without a safe relative path")
            continue
        if rel in entries:
            failures.append(f"{MEDIA_REGISTER_REL} lists {rel} more than once")
        entries[rel] = row
    quarantined: dict[str, str] = {}
    raw_quarantine = data.get("quarantined", [])
    if not isinstance(raw_quarantine, list):
        failures.append(f"{MEDIA_REGISTER_REL} quarantined must be a list")
        raw_quarantine = []
    for record in raw_quarantine:
        if not isinstance(record, dict) or not isinstance(record.get("sha256"), list):
            failures.append(f"{MEDIA_REGISTER_REL} quarantined records need an id and a sha256 list")
            continue
        for digest in record["sha256"]:
            if isinstance(digest, str) and HEX_SHA256_RE.match(digest):
                quarantined[digest] = str(record.get("id") or "unnamed")
            else:
                failures.append(f"{MEDIA_REGISTER_REL} quarantined record {record.get('id')} has an invalid digest")
    return entries, quarantined


def _check_media_rights(rel: str, digest: str, entry: dict | None, failures: list[str]) -> None:
    if entry is None:
        failures.append(
            f"Media file {rel} has no approved rights record in {MEDIA_REGISTER_REL} "
            "(asset policy: unknown terms mean quarantine)"
        )
        return
    problems = []
    if entry.get("sha256") != digest:
        problems.append("sha256 does not match the file")
    if entry.get("public_redistribution") != "approved":
        problems.append("public_redistribution is not 'approved'")
    license_id = entry.get("license")
    if not isinstance(license_id, str) or license_id.strip().lower() not in APPROVED_PROJECT_LICENSES:
        problems.append("license is not an approved project license")
    for field in ("id", "creator", "decision"):
        value = entry.get(field)
        if not isinstance(value, str) or not value.strip():
            problems.append(f"{field} is empty")
    if problems:
        failures.append(f"Media file {rel} rights record is not admissible: {'; '.join(problems)}")


def audit_repo(repo_root: Path) -> dict:
    """Audit repository files for secrets, signing keys, personal paths, media, contamination, and root LICENSE."""
    repo_root = Path(repo_root)
    if not repo_root.is_dir():
        return {
            "ok": False,
            "scanned_file_count": 0,
            "root_license_present": False,
            "failures": [f"Repository root does not exist or is not a directory: {repo_root.name}"],
            "release_blockers": ["Repository root is missing or invalid"],
            "reference_mentions": {},
        }
    repo_root = repo_root.resolve()
    files = _repo_files(repo_root)
    failures: list[str] = []
    release_blockers: list[str] = []
    reference_mentions = collections.defaultdict(list)

    root_license_present = _has_root_license(repo_root)
    if not root_license_present:
        release_blockers.append("Repository root LICENSE file is missing")

    media_entries, quarantined_digests = _load_media_register(repo_root, failures)
    present = set(files)
    for rel in sorted(media_entries):
        if rel not in present:
            failures.append(f"{MEDIA_REGISTER_REL} lists {rel}, which is not in the repository (stale rights record)")

    for rel in files:
        path = repo_root / rel
        in_shipped_tree = rel.startswith(("game/", "lab/"))
        ext = path.suffix.lower()
        if ext in FORBIDDEN_KEY_EXTS:
            failures.append(f"Repository contains disallowed signing/key file: {rel}")
        if in_shipped_tree and ext in FORBIDDEN_MEDIA_EXTS:
            failures.append(f"Shipped source tree contains external binary/media file: {rel}")
        if path.is_symlink():
            if in_shipped_tree:
                failures.append(f"Shipped source tree contains symlink: {rel}")
            else:
                try:
                    target_text = os.readlink(path)
                except OSError:
                    target_text = ""
                failures.extend(_scan_text(f"{rel} (symlink)", target_text, include_contamination=False))
            continue

        raw = path.read_bytes()
        if ext in REGISTERED_MEDIA_EXTS or quarantined_digests:
            digest = _sha256_bytes(raw)
            if digest in quarantined_digests:
                failures.append(
                    f"Repository contains quarantined media {rel} "
                    f"(matches {quarantined_digests[digest]} in {MEDIA_REGISTER_REL})"
                )
            elif ext in REGISTERED_MEDIA_EXTS and not in_shipped_tree:
                _check_media_rights(rel, digest, media_entries.get(rel), failures)
        text = raw.decode("utf-8", errors="ignore")
        # Personal paths and secrets are disallowed EVERYWHERE in the repository.
        failures.extend(_scan_text(rel, text, include_contamination=False))

        if ext == ".zip":
            try:
                with zipfile.ZipFile(path, "r") as nested_zf:
                    remaining = DEFAULT_BUDGET_BYTES
                    for info in nested_zf.infolist():
                        if info.is_dir():
                            continue
                        if Path(info.filename).suffix.lower() in FORBIDDEN_KEY_EXTS:
                            failures.append(f"Nested ZIP {rel} contains disallowed signing/key file: {info.filename}")
                        m_bytes, read_err = _read_zip_member_bounded(nested_zf, info, remaining)
                        if read_err is not None:
                            failures.append(f"Nested ZIP archive {rel} error: {read_err}")
                            continue
                        assert m_bytes is not None
                        remaining -= len(m_bytes)
                        m_text = m_bytes.decode("utf-8", errors="ignore")
                        failures.extend(_scan_text(f"{rel}:{info.filename}", m_text, include_contamination=False))
            except (zipfile.BadZipFile, RuntimeError, zlib.error, EOFError, OSError) as exc:
                failures.append(f"Corrupt or unreadable ZIP archive in repository: {rel} ({exc})")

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
    parser.add_argument("--signing-receipt", type=Path,
                        help="Optional verified signing-receipt.json from scripts/sign_windows.py for signed CivicPulse.exe")
    parser.add_argument("--require-commercial-clearance", action="store_true",
                        help="Exit non-zero if NOASSERTION or release blockers remain unresolved")
    args = parser.parse_args(argv)

    if not args.zip and not args.repo:
        parser.error("Provide --zip, --repo, or both")

    lock: object = _UNSET
    if args.build_lock:
        try:
            lock = json.loads(args.build_lock.read_text(encoding="utf-8"))
        except (OSError, UnicodeDecodeError, json.JSONDecodeError) as exc:
            print(f"FAIL engineering audit | commercial_release_cleared=False\nFAIL: Invalid --build-lock: {exc}")
            return 1
        if not isinstance(lock, dict):
            print("FAIL engineering audit | commercial_release_cleared=False\nFAIL: --build-lock must contain a JSON object")
            return 1

    receipt_data: object = None
    if args.signing_receipt:
        try:
            receipt_data = json.loads(args.signing_receipt.read_text(encoding="utf-8"))
        except (OSError, UnicodeDecodeError, json.JSONDecodeError) as exc:
            print(f"FAIL engineering audit | commercial_release_cleared=False\nFAIL: Invalid --signing-receipt: {exc}")
            return 1
        if not isinstance(receipt_data, dict):
            print("FAIL engineering audit | commercial_release_cleared=False\nFAIL: --signing-receipt must contain a JSON object")
            return 1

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
            signing_receipt=receipt_data,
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
    seen_blockers = set()
    for blocker in list(result.get("release_blockers", [])) + list(result.get("repo", {}).get("release_blockers", [])):
        if blocker not in seen_blockers:
            seen_blockers.add(blocker)
            print("BLOCKER:", blocker)

    if not engineering_ok:
        return 1
    if args.require_commercial_clearance and not commercial_ok:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
