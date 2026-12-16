import hashlib
import json
import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
import unittest

from scripts import audit_package as audit
from scripts import private_desktop as desktop
from scripts import sign_windows as signer
from tests.test_package_audit import make_synthetic_package


UNSIGNED_BYTES = b"FAKE-WINDOWS-RELEASE-TEMPLATE-EXE"
SIGNED_BYTES = b"FAKE-WINDOWS-RELEASE-TEMPLATE-EXE-AUTHENTICODE-SIG"
TEST_THUMBPRINT = "0123456789abcdef0123456789abcdef01234567"


class SignWindowsTests(unittest.TestCase):
    def _make_lock(self, directory: Path) -> Path:
        lock = {
            "engine": {
                "version": "4.7.2.stable.official.ed1daf0bf",
                "binaries_sha256": {
                    "windows_release_x86_64.exe": hashlib.sha256(UNSIGNED_BYTES).hexdigest(),
                },
            }
        }
        p = directory / "build-lock.json"
        p.write_text(json.dumps(lock), encoding="utf-8")
        return p

    def test_dry_run_verifies_unsigned_hash_and_redacts_secrets_and_tool_paths(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            fake_repo = root / "repo"
            fake_repo.mkdir()
            work = root / "out"
            work.mkdir()
            lock = self._make_lock(fake_repo)
            exe = work / "CivicPulse.exe"
            exe.write_bytes(UNSIGNED_BYTES)
            receipt_path = work / "signing-receipt.json"

            fake_win_tool = "C:" + "\\Us" + "ers\\Alice\\SDK\\bin\\signtool.exe"
            # Verify Windows user-path signtool and env fallback are both redacted cleanly.
            old_env = os.environ.get("USS_SIGN_THUMBPRINT")
            os.environ["USS_SIGN_THUMBPRINT"] = TEST_THUMBPRINT
            try:
                receipt = signer.sign_and_verify(
                    exe,
                    receipt_path,
                    build_lock_path=lock,
                    repo_root=fake_repo,
                    signtool=fake_win_tool,
                    dry_run=True,
                )
            finally:
                if old_env is None:
                    os.environ.pop("USS_SIGN_THUMBPRINT", None)
                else:
                    os.environ["USS_SIGN_THUMBPRINT"] = old_env

            self.assertTrue(receipt["dry_run"])
            self.assertFalse(receipt["verified"])
            self.assertEqual(receipt["planned_sign_command"][0], "signtool.exe")
            self.assertEqual(receipt["planned_sign_command"][-1], "CivicPulse.exe")
            self.assertEqual(receipt["certificate_thumbprint_redacted"], "sha1:...01234567")
            raw = receipt_path.read_text(encoding="utf-8")
            self.assertNotIn("Alice", raw)
            self.assertNotIn(TEST_THUMBPRINT.upper(), raw)
            self.assertNotIn(str(work), raw)

    def test_rejects_symlinks_in_repo_key_files_bad_urls_shell_chars_and_wrong_names(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            fake_repo = root / "repo"
            fake_repo.mkdir()
            work = root / "out"
            work.mkdir()
            lock = self._make_lock(fake_repo)

            in_repo_exe = fake_repo / "CivicPulse.exe"
            in_repo_exe.write_bytes(UNSIGNED_BYTES)
            with self.assertRaises(ValueError):
                signer.sign_and_verify(in_repo_exe, work / "r.json", thumbprint=TEST_THUMBPRINT,
                                       build_lock_path=lock, repo_root=fake_repo, dry_run=True)

            exe = work / "CivicPulse.exe"
            exe.write_bytes(UNSIGNED_BYTES)
            with self.assertRaises(ValueError):
                signer.sign_and_verify(exe, fake_repo / "r.json", thumbprint=TEST_THUMBPRINT,
                                       build_lock_path=lock, repo_root=fake_repo, dry_run=True)

            # Symlink CivicPulse.exe -> secret.pfx must be rejected.
            pfx = work / "secret.pfx"
            pfx.write_bytes(UNSIGNED_BYTES)
            sym_exe = work / "link"
            sym_exe.mkdir()
            (sym_exe / "CivicPulse.exe").symlink_to(pfx)
            with self.assertRaises(ValueError):
                signer.sign_and_verify(sym_exe / "CivicPulse.exe", work / "r.json", thumbprint=TEST_THUMBPRINT,
                                       build_lock_path=lock, repo_root=fake_repo, dry_run=True)

            # Symlink --out-receipt must be rejected.
            target_file = work / "victim.txt"
            target_file.write_text("KEEP", encoding="utf-8")
            sym_receipt = work / "receipt_link.json"
            sym_receipt.symlink_to(target_file)
            with self.assertRaises(ValueError):
                signer.sign_and_verify(exe, sym_receipt, thumbprint=TEST_THUMBPRINT,
                                       build_lock_path=lock, repo_root=fake_repo, dry_run=True)
            self.assertEqual(target_file.read_text(encoding="utf-8"), "KEEP")

            # Reject bad thumbprint, non-HTTPS URL, shell metacharacters, script signtool, wrong filename.
            with self.assertRaises(ValueError):
                signer.sign_and_verify(exe, work / "r.json", thumbprint="not-hex",
                                       build_lock_path=lock, repo_root=fake_repo, dry_run=True)
            with self.assertRaises(ValueError):
                signer.sign_and_verify(exe, work / "r.json", thumbprint=TEST_THUMBPRINT,
                                       timestamp_url="https://timestamp.example.com/?a=1&b=2",
                                       build_lock_path=lock, repo_root=fake_repo, dry_run=True)
            with self.assertRaises(ValueError):
                signer.sign_and_verify(exe, work / "r.json", thumbprint=TEST_THUMBPRINT,
                                       signtool="evil.bat",
                                       build_lock_path=lock, repo_root=fake_repo, dry_run=True)
            wrong = work / "Other.exe"
            wrong.write_bytes(UNSIGNED_BYTES)
            with self.assertRaises(ValueError):
                signer.sign_and_verify(wrong, work / "r.json", thumbprint=TEST_THUMBPRINT,
                                       build_lock_path=lock, repo_root=fake_repo, dry_run=True)

    def test_signed_exe_receipt_verify_only_and_fail_closed_audit_checks(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            fake_repo = root / "repo"
            fake_repo.mkdir()
            work = root / "out"
            work.mkdir()
            lock_path = self._make_lock(fake_repo)
            exe = work / "CivicPulse.exe"
            exe.write_bytes(UNSIGNED_BYTES)
            receipt_path = work / "signing-receipt.json"

            def fake_runner(cmd, **kwargs):
                if cmd[1] == "sign":
                    exe.write_bytes(SIGNED_BYTES)
                return subprocess.CompletedProcess(cmd, 0, stdout="OK", stderr="")

            receipt = signer.sign_and_verify(
                exe,
                receipt_path,
                thumbprint=TEST_THUMBPRINT,
                build_lock_path=lock_path,
                repo_root=fake_repo,
                signtool="signtool.exe",
                runner=fake_runner,
            )
            self.assertTrue(receipt["verified"])
            self.assertEqual(receipt["signed_sha256"], hashlib.sha256(SIGNED_BYTES).hexdigest())

            # --verify-only succeeds on signed binary.
            v_receipt = signer.sign_and_verify(
                exe,
                work / "verify-receipt.json",
                build_lock_path=lock_path,
                repo_root=fake_repo,
                signtool="signtool.exe",
                verify_only=True,
                runner=fake_runner,
            )
            self.assertTrue(v_receipt["verified"])
            self.assertTrue(v_receipt["verify_only"])

            # private_desktop template verifier accepts signed exe ONLY on release channel with valid receipt.
            pin = hashlib.sha256(UNSIGNED_BYTES).hexdigest()
            desktop._verify_template_for_channel(exe, pin, "release", receipt_path)
            with self.assertRaises(ValueError):
                desktop._verify_template_for_channel(exe, pin, "engineering", receipt_path)

            # Audit signed package with receipt vs fail-closed tampering cases.
            release_readme = desktop.RELEASE_README.replace("\n", "\r\n").encode("utf-8")
            z_signed, lock_dict = make_synthetic_package(
                root / "pkg_signed",
                exe_bytes=SIGNED_BYTES,
                readme=release_readme,
                assets_license="LicenseRef-ZeroState-Commercial",
                scope="Windows x64 offline release distribution (LicenseRef-ZeroState-Commercial).",
                assets_scope="Approved release distribution under LicenseRef-ZeroState-Commercial",
                assets_decision="Owner-authorized release rights cleared.",
            )
            self.assertFalse(audit.audit_zip(z_signed, build_lock=lock_dict)["engineering_audit_passed"])

            rep_ok = audit.audit_zip(z_signed, build_lock=lock_dict, signing_receipt=receipt)
            self.assertTrue(rep_ok["engineering_audit_passed"], rep_ok["failures"])
            self.assertTrue(rep_ok["rights"]["authenticode_signed"])

            # Fail closed on dry_run, missing signtool_sign_ok, unredacted thumbprint, personal path leak, or missing lock.
            fake_leak_path = "/" + "ho" + "me/alice/secret"
            for bad_receipt in (
                dict(receipt, dry_run=True),
                dict(receipt, signtool_sign_ok=False),
                dict(receipt, certificate_thumbprint_redacted=TEST_THUMBPRINT.upper()),
                dict(receipt, note=fake_leak_path),
            ):
                rep_bad = audit.audit_zip(z_signed, build_lock=lock_dict, signing_receipt=bad_receipt)
                self.assertFalse(rep_bad["engineering_audit_passed"])
                self.assertFalse(rep_bad["rights"]["authenticode_signed"])

            # Release README carrying mixed private wording must fail closed.
            mixed_readme = (desktop.RELEASE_README + "\nLocal engineering review only\n").replace("\n", "\r\n").encode("utf-8")
            z_mixed, lock_m = make_synthetic_package(
                root / "pkg_mixed",
                exe_bytes=SIGNED_BYTES,
                readme=mixed_readme,
                assets_license="MIT",
                scope="Authorized commercial distribution",
                assets_scope="Authorized commercial distribution",
                assets_decision="Approved",
            )
            rep_mixed = audit.audit_zip(z_mixed, build_lock=lock_m, signing_receipt=receipt)
            self.assertFalse(rep_mixed["engineering_audit_passed"])
            self.assertFalse(rep_mixed["commercial_release_cleared"])

    def test_release_channel_license_guardrails_require_non_empty_root_license(self):
        with TemporaryDirectory() as tmp:
            repo = Path(tmp) / "repo"
            repo.mkdir()
            with self.assertRaises(ValueError):
                desktop._resolve_release_license("MIT", repo)

            # Empty 0-byte LICENSE must still fail closed.
            (repo / "LICENSE").write_text("", encoding="utf-8")
            with self.assertRaises(ValueError):
                desktop._resolve_release_license("MIT", repo)

            (repo / "LICENSE").write_text("Zero State LLC Commercial License\n", encoding="utf-8")
            with self.assertRaises(ValueError):
                desktop._resolve_release_license("NOASSERTION", repo)
            with self.assertRaises(ValueError):
                desktop._resolve_release_license("GPL-3.0", repo)
            self.assertEqual(
                desktop._resolve_release_license("licenseref-zerostate-commercial", repo),
                "LicenseRef-ZeroState-Commercial",
            )

            # CLI main() exits 0 on valid dry-run and 1 on error.
            work = Path(tmp) / "cli_out"
            work.mkdir()
            lock_p = self._make_lock(repo)
            exe = work / "CivicPulse.exe"
            exe.write_bytes(UNSIGNED_BYTES)
            rc_ok = signer.main([
                "--exe", str(exe),
                "--out-receipt", str(work / "r.json"),
                "--thumbprint", TEST_THUMBPRINT,
                "--build-lock", str(lock_p),
                "--dry-run",
            ])
            self.assertEqual(rc_ok, 0)
            rc_bad = signer.main([
                "--exe", str(work / "missing.exe"),
                "--out-receipt", str(work / "r2.json"),
                "--thumbprint", TEST_THUMBPRINT,
                "--build-lock", str(lock_p),
                "--dry-run",
            ])
            self.assertEqual(rc_bad, 1)


if __name__ == "__main__":
    unittest.main()
