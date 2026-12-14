"""Credential-free Windows Authenticode signing and verification wrapper for CivicPulse.exe.

Signs an already-exported unsigned CivicPulse.exe (verified against contracts/build-lock.json)
using the operator's local Windows certificate store thumbprint and RFC 3161 timestamping,
then verifies the resulting signature via `signtool.exe verify /pa /v` and emits a sanitized
signing receipt JSON with zero secrets or personal file paths.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import sys

if __package__:
    from . import audit_package as audit
else:
    import audit_package as audit

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_BUILD_LOCK = ROOT / "contracts/build-lock.json"
DEFAULT_TIMESTAMP_URL = "https://timestamp.digicert.com"
RECEIPT_SCHEMA = "uss-signing-receipt-v1"
THUMBPRINT_RE = re.compile(r"^[0-9a-fA-F]{40}(?:[0-9a-fA-F]{24})?$")
HTTPS_URL_RE = re.compile(r"^https://[A-Za-z0-9._-]+(?::[0-9]+)?(?:/[A-Za-z0-9._~:/?#\[\]@()*+,=-]*)?$")
FORBIDDEN_KEY_EXTS = audit.FORBIDDEN_KEY_EXTS
FORBIDDEN_TOOL_EXTS = frozenset({".bat", ".cmd", ".ps1", ".vbs", ".js"})
HEX_SHA256_RE = audit.HEX_SHA256_RE


def _basename(token: str) -> str:
    return re.split(r"[/\\]", token)[-1]


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def _reject_symlinks_in_chain(path: Path, label: str, *, require_file: bool = False) -> Path:
    path = Path(path)
    if path.is_symlink():
        raise ValueError(f"{label} symlink rejected")
    for ancestor in path.parents:
        if ancestor.is_symlink():
            raise ValueError(f"{label} parent symlink rejected")
    if require_file:
        try:
            st = path.lstat()
        except OSError as exc:
            raise ValueError(f"{label} does not exist: {_basename(str(path))}") from exc
        if stat.S_ISLNK(st.st_mode) or not stat.S_ISREG(st.st_mode):
            raise ValueError(f"{label} must be a regular file (symlinks rejected)")
    return path.resolve()


def load_locked_exe_sha256(build_lock_path: Path = DEFAULT_BUILD_LOCK) -> str:
    resolved_lock = _reject_symlinks_in_chain(build_lock_path, "--build-lock", require_file=True)
    data = json.loads(resolved_lock.read_text(encoding="utf-8"))
    if not isinstance(data, dict):
        raise ValueError("build-lock must be a JSON object")
    engine = data.get("engine")
    binaries = engine.get("binaries_sha256") if isinstance(engine, dict) else None
    exe_sha = binaries.get("windows_release_x86_64.exe") if isinstance(binaries, dict) else None
    if not isinstance(exe_sha, str) or not HEX_SHA256_RE.fullmatch(exe_sha.lower()):
        raise ValueError("build-lock missing valid windows_release_x86_64.exe SHA-256")
    return exe_sha.lower()


def validate_thumbprint(raw: str | None) -> str:
    if not isinstance(raw, str):
        raise ValueError("Missing certificate thumbprint (pass --thumbprint or set USS_SIGN_THUMBPRINT)")
    cleaned = raw.strip().replace(" ", "").replace(":", "")
    if not THUMBPRINT_RE.fullmatch(cleaned):
        raise ValueError("Certificate thumbprint must be 40 (SHA-1) or 64 (SHA-256) hex characters")
    return cleaned.upper()


def redact_thumbprint(thumbprint: str) -> str:
    algo = "sha256" if len(thumbprint) == 64 else "sha1"
    return f"{algo}:...{thumbprint[-8:]}"


def validate_timestamp_url(url: str) -> str:
    if not isinstance(url, str) or not HTTPS_URL_RE.fullmatch(url.strip()):
        raise ValueError(f"Timestamp URL must be a valid https:// URL without shell characters (got {url!r})")
    return url.strip()


def assert_outside_repo(resolved_path: Path, repo_root: Path, label: str) -> None:
    resolved_root = Path(repo_root).resolve()
    if resolved_path.is_relative_to(resolved_root):
        raise ValueError(f"{label} must live outside the repository checkout")


def assert_no_key_extension(path: Path, label: str) -> None:
    if Path(path).suffix.lower() in FORBIDDEN_KEY_EXTS:
        raise ValueError(f"{label} must not reference a private key or certificate file")


def _validate_signtool(signtool: str | None) -> str:
    tool = signtool or shutil.which("signtool.exe") or shutil.which("signtool") or "signtool.exe"
    name = _basename(tool)
    if Path(name).suffix.lower() in FORBIDDEN_TOOL_EXTS:
        raise ValueError(f"Refusing script wrapper for --signtool: {name}")
    if name.lower() not in ("signtool.exe", "signtool"):
        raise ValueError(f"Unexpected --signtool executable name: {name}")
    return tool


def build_sign_command(
    signtool: str,
    exe_path: Path,
    thumbprint: str,
    timestamp_url: str,
) -> list[str]:
    return [
        signtool,
        "sign",
        "/fd", "SHA256",
        "/tr", timestamp_url,
        "/td", "SHA256",
        "/sha1", thumbprint,
        str(exe_path),
    ]


def build_verify_command(signtool: str, exe_path: Path) -> list[str]:
    return [signtool, "verify", "/pa", "/v", str(exe_path)]


def _redacted_command(cmd: list[str], thumbprint: str) -> list[str]:
    redacted_tp = redact_thumbprint(thumbprint)
    out = []
    for idx, token in enumerate(cmd):
        if token == thumbprint:
            out.append(redacted_tp)
        elif idx == 0 or idx == len(cmd) - 1:
            out.append(_basename(token))
        else:
            out.append(token)
    return out


def _write_sanitized_receipt(out_receipt: Path, receipt: dict) -> None:
    serialized = json.dumps(receipt, indent=2, sort_keys=True) + "\n"
    leaks = audit._scan_text("signing-receipt.json", serialized, include_contamination=False)
    if leaks:
        raise ValueError("Refusing to write unsanitized signing receipt: " + "; ".join(leaks))
    out_receipt.parent.mkdir(parents=True, exist_ok=True)
    if out_receipt.is_symlink() or out_receipt.parent.is_symlink():
        raise ValueError("--out-receipt symlink rejected")
    out_receipt.write_text(serialized, encoding="utf-8")


def sign_and_verify(
    exe_path: Path,
    out_receipt: Path,
    *,
    thumbprint: str | None = None,
    timestamp_url: str = DEFAULT_TIMESTAMP_URL,
    build_lock_path: Path = DEFAULT_BUILD_LOCK,
    repo_root: Path = ROOT,
    signtool: str | None = None,
    dry_run: bool = False,
    verify_only: bool = False,
    runner=subprocess.run,
) -> dict:
    exe_path = Path(exe_path)
    out_receipt = Path(out_receipt)
    assert_no_key_extension(exe_path, "--exe")
    assert_no_key_extension(out_receipt, "--out-receipt")

    resolved_exe = _reject_symlinks_in_chain(exe_path, "--exe", require_file=True)
    resolved_receipt = _reject_symlinks_in_chain(out_receipt, "--out-receipt", require_file=False)
    assert_no_key_extension(resolved_exe, "--exe")
    assert_no_key_extension(resolved_receipt, "--out-receipt")
    assert_outside_repo(resolved_exe, repo_root, "--exe")
    assert_outside_repo(resolved_receipt, repo_root, "--out-receipt")

    if resolved_exe.name != "CivicPulse.exe":
        raise ValueError(f"Target executable must be named CivicPulse.exe (got {resolved_exe.name})")

    ts_url = validate_timestamp_url(timestamp_url)
    expected_unsigned = load_locked_exe_sha256(build_lock_path)
    before_sha = sha256_file(resolved_exe)
    tool = _validate_signtool(signtool)

    if verify_only:
        verify_cmd = build_verify_command(tool, resolved_exe)
        proc = runner(verify_cmd, capture_output=True, text=True, encoding="utf-8", errors="replace", check=False)
        verified_ok = proc.returncode == 0 and before_sha != expected_unsigned
        receipt = {
            "schema": RECEIPT_SCHEMA,
            "target_filename": resolved_exe.name,
            "unsigned_sha256": expected_unsigned,
            "signed_sha256": before_sha,
            "timestamp_url": ts_url,
            "certificate_thumbprint_redacted": None,
            "dry_run": False,
            "verify_only": True,
            "signtool_sign_ok": None,
            "signtool_verify_ok": proc.returncode == 0,
            "verified": verified_ok,
        }
        _write_sanitized_receipt(resolved_receipt, receipt)
        if not verified_ok:
            raise ValueError(
                "Authenticode verification failed or executable is still unsigned "
                f"(exit={proc.returncode})"
            )
        return receipt

    tp = validate_thumbprint(thumbprint if thumbprint is not None else os.environ.get("USS_SIGN_THUMBPRINT"))
    if before_sha != expected_unsigned:
        raise ValueError(
            f"Refusing to sign {resolved_exe.name}: SHA-256 ({before_sha}) does not match "
            f"locked unsigned windows_release_x86_64.exe ({expected_unsigned})"
        )

    sign_cmd = build_sign_command(tool, resolved_exe, tp, ts_url)
    verify_cmd = build_verify_command(tool, resolved_exe)

    if dry_run:
        receipt = {
            "schema": RECEIPT_SCHEMA,
            "target_filename": resolved_exe.name,
            "unsigned_sha256": expected_unsigned,
            "signed_sha256": None,
            "timestamp_url": ts_url,
            "certificate_thumbprint_redacted": redact_thumbprint(tp),
            "planned_sign_command": _redacted_command(sign_cmd, tp),
            "planned_verify_command": _redacted_command(verify_cmd, tp),
            "dry_run": True,
            "verify_only": False,
            "signtool_sign_ok": False,
            "signtool_verify_ok": False,
            "verified": False,
        }
        _write_sanitized_receipt(resolved_receipt, receipt)
        return receipt

    sign_proc = runner(sign_cmd, capture_output=True, text=True, encoding="utf-8", errors="replace", check=False)
    sign_ok = sign_proc.returncode == 0
    verify_ok = False
    after_sha = sha256_file(resolved_exe)
    if sign_ok:
        verify_proc = runner(verify_cmd, capture_output=True, text=True, encoding="utf-8", errors="replace", check=False)
        verify_ok = verify_proc.returncode == 0

    verified = sign_ok and verify_ok and after_sha != expected_unsigned
    receipt = {
        "schema": RECEIPT_SCHEMA,
        "target_filename": resolved_exe.name,
        "unsigned_sha256": expected_unsigned,
        "signed_sha256": after_sha,
        "timestamp_url": ts_url,
        "certificate_thumbprint_redacted": redact_thumbprint(tp),
        "dry_run": False,
        "verify_only": False,
        "signtool_sign_ok": sign_ok,
        "signtool_verify_ok": verify_ok,
        "verified": verified,
    }
    _write_sanitized_receipt(resolved_receipt, receipt)
    if not verified:
        raise ValueError(
            f"Authenticode sign/verify failed (sign_ok={sign_ok}, verify_ok={verify_ok}, changed={after_sha != expected_unsigned})"
        )
    return receipt


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--exe", type=Path, required=True, help="Path to CivicPulse.exe outside the repository")
    parser.add_argument("--out-receipt", type=Path, required=True, help="Output path for sanitized signing-receipt.json outside the repository")
    parser.add_argument("--thumbprint", help="Certificate thumbprint in Windows store (or set USS_SIGN_THUMBPRINT)")
    parser.add_argument("--timestamp-url", default=DEFAULT_TIMESTAMP_URL, help="RFC 3161 HTTPS timestamp server URL")
    parser.add_argument("--build-lock", type=Path, default=DEFAULT_BUILD_LOCK, help="Path to contracts/build-lock.json")
    parser.add_argument("--signtool", help="Optional explicit path to signtool.exe")
    parser.add_argument("--dry-run", action="store_true", help="Verify unsigned hash and write planned dry-run receipt without signing")
    parser.add_argument("--verify-only", action="store_true", help="Verify an already-signed executable with signtool verify /pa")
    args = parser.parse_args(argv)

    if args.dry_run and args.verify_only:
        parser.error("--dry-run and --verify-only are mutually exclusive")
    try:
        receipt = sign_and_verify(
            args.exe,
            args.out_receipt,
            thumbprint=args.thumbprint,
            timestamp_url=args.timestamp_url,
            build_lock_path=args.build_lock,
            signtool=args.signtool,
            dry_run=args.dry_run,
            verify_only=args.verify_only,
        )
    except (OSError, ValueError) as exc:
        print(f"FAIL sign_windows: {exc}", file=sys.stderr)
        return 1
    mode = "DRY-RUN" if receipt["dry_run"] else ("VERIFIED" if receipt["verified"] else "FAILED")
    print(f"PASS sign_windows [{mode}] {receipt['target_filename']} -> {args.out_receipt.name}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
