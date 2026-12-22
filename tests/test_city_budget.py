"""Lane city-render (U-15 A15): the windowed render budget runner must not pass on engine diagnostics."""
import importlib.util
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("run_budget", ROOT / "tests/city/run_budget.py")
run_budget = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(run_budget)


class BudgetDiagnostics(unittest.TestCase):
    def test_engine_errors_fail_even_when_godot_exits_zero(self):
        log = "Godot Engine v4.7.2.stable.official\nSCRIPT ERROR: Invalid call. Nonexistent function 'split'.\n   at: _contract\n"
        stdout = "RENDER 00-title tick=0\nERROR: Out of bounds get index '3'\nPASS render budget stations=8\n"
        self.assertEqual(run_budget.diagnostics(log, stdout), [
            "SCRIPT ERROR: Invalid call. Nonexistent function 'split'.",
            "ERROR: Out of bounds get index '3'",
        ])

    def test_clean_run_has_no_diagnostics(self):
        clean = "Godot Engine v4.7.2.stable.official\nRENDER 00-title tick=0\nPASS render budget stations=8\n"
        self.assertEqual(run_budget.diagnostics(clean, clean), [])


if __name__ == "__main__":
    unittest.main()
