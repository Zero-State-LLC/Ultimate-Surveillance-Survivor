from pathlib import Path
import re
import tomllib
import unittest

from scripts import audit_package as audit
from scripts import private_desktop as desktop

ROOT = Path(__file__).resolve().parents[1]
PACKAGING = ROOT / "packaging"


class PackagingTemplateTests(unittest.TestCase):
    def test_itch_manifest_parses_and_references_only_shipped_launchers(self):
        itch_path = PACKAGING / "itch/.itch.toml"
        self.assertTrue(itch_path.is_file())
        raw = itch_path.read_text(encoding="utf-8")
        data = tomllib.loads(raw)
        actions = data.get("actions", [])
        self.assertGreaterEqual(len(actions), 3)
        paths = {a["path"] for a in actions}
        self.assertEqual(paths, {"CivicPulse.exe", "Tutorial.cmd", "Operations.cmd"})
        self.assertTrue(paths.issubset(desktop.MEMBERS))
        # Offline privacy (constitution §9): no itch.io OAuth scope or API token injection allowed.
        for action in actions:
            self.assertNotIn("scope", action, f"Offline manifest must not request itch.io scope: {action}")
        self.assertEqual(audit._scan_text(str(itch_path.name), raw), [])

    def test_steampipe_vdf_templates_are_balanced_safe_and_cover_all_shipped_members(self):
        app_vdf = (PACKAGING / "steam/app_build.vdf.template").read_text(encoding="utf-8")
        depot_vdf = (PACKAGING / "steam/depot_windows_x64.vdf.template").read_text(encoding="utf-8")
        for label, text in (("app_build", app_vdf), ("depot_windows_x64", depot_vdf)):
            self.assertEqual(text.count("{"), text.count("}"), f"unbalanced braces in {label}")
            self.assertEqual(text.count('"') % 2, 0, f"unbalanced quotes in {label}")
            self.assertEqual(audit._scan_text(label, text), [])

        # App build must keep placeholder IDs and preview mode enabled by default.
        self.assertIn("<REPLACE_WITH_STEAM_APP_ID>", app_vdf)
        self.assertIn("<REPLACE_WITH_WINDOWS_X64_DEPOT_ID>", app_vdf)
        self.assertIn('"Preview" "1"', app_vdf)
        self.assertIsNone(re.search(r'"AppID"\s+"[0-9]+"', app_vdf))

        # Depot must map every single audited payload member and exclude private keys/logs.
        mapped = set(re.findall(r'"LocalPath"\s+"([^"]+)"', depot_vdf))
        self.assertEqual(mapped, set(desktop.MEMBERS))
        for forbidden in ("*.pfx", "*.p12", "*.pem", "*.key", "*.log"):
            self.assertIn(f'"FileExclusion" "{forbidden}"', depot_vdf)


if __name__ == "__main__":
    unittest.main()
