"""Check the U-20 launch protocol with a stand-in executable."""
import sys
import tempfile
import unittest
from pathlib import Path

from startup import measure

HOME = "HOME Residential Wedge"
READY = "READY Civic Pulse " + "9bc770cf578385596d1854d03691bcd8bef29473b02f3ebe341d7660cbc8a2d5"


@unittest.skipUnless(sys.platform == "linux", "Linux executable probe")
class Startup(unittest.TestCase):
    def launch(self, script):
        with tempfile.TemporaryDirectory() as directory:
            command = Path(directory) / "test game"
            command.write_text("#!/bin/sh\nset -eu\n" + script)
            command.chmod(0o700)
            return measure(command, 2)

    def test_fresh_profile_for_each_default_launch(self):
        report = self.launch(f"""
            test "$*" = "--headless --quit-after 3"
            test "$XDG_DATA_HOME" = "$HOME/data"
            test "$XDG_CONFIG_HOME" = "$HOME/config"
            test "$XDG_CACHE_HOME" = "$HOME/cache"
            mkdir "$XDG_DATA_HOME"
            echo '{HOME}'
            echo '{READY}'
        """)
        self.assertEqual(len(report["ready_ms"]), 2)
        self.assertGreater(min(report["ready_ms"]), 0)
        self.assertEqual(report["recipe"], READY.split()[-1])

    def test_incomplete_or_ambiguous_startups_are_rejected(self):
        for lines in ([READY], [READY, HOME], [HOME], [HOME, READY, READY],
                      [HOME, READY[:-1]], [HOME, READY, "SCRIPT ERROR: failed"]):
            with self.subTest(lines=lines), self.assertRaises(ValueError):
                self.launch("\n".join(f"echo '{line}'" for line in lines))

    def test_nonzero_exit_invalidates_a_ready_sample(self):
        with self.assertRaises(ValueError):
            self.launch(f"echo '{HOME}'\necho '{READY}'\nexit 1")

    def test_refuse_to_combine_distinct_worlds(self):
        with self.assertRaisesRegex(ValueError, "recipe"):
            self.launch(f"""
                echo '{HOME}'
                if mkdir "$0.first" 2>/dev/null; then
                    echo '{READY}'
                else
                    echo '{READY[:-1]}0'
                fi
            """)


if __name__ == "__main__":
    unittest.main()
