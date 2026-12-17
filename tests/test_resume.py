"""Reproduce the dependency transition after the corridor and compiler land."""
import json
from pathlib import Path
import runpy
import unittest

ROOT = Path(__file__).resolve().parents[1]
launcher = runpy.run_path(str(ROOT / "scripts/resume.py"))
check_graph = launcher["check_graph"]


class ResumeQueue(unittest.TestCase):
    def setUp(self):
        self.plan = json.loads((ROOT / "plan.json").read_text(encoding="utf-8"))
        self.issues, self.relationships = {}, {}
        self.add("WF-MAP", "Ultimate implementation readiness", "wayfinder:map", "closed")
        self.add("USS-SPEC", "Ultimate Surveillance Survivor implementation specification", "ready-for-agent", "open")
        for group, parent in [("wayfinder", "WF-MAP"), ("implementation", "USS-SPEC")]:
            for task in self.plan[group]:
                key = task["id"]
                label = ("wayfinder:" + task["type"] if group == "wayfinder" else
                         "ready-for-human" if key == "U-24" else "ready-for-agent")
                state = "closed" if group == "wayfinder" or key in ("U-01", "U-02", "U-03") else "open"
                self.add(key, task["title"], label, state)
            self.relationships[self.path(parent, "sub_issues")] = [self.issues[t["id"]] for t in self.plan[group]]
        for t in self.plan["wayfinder"] + self.plan["implementation"]:
            self.relationships[self.path(t["id"])] = [self.issues[k] for k in t["blocked_by"]]

    def path(self, key, suffix="dependencies/blocked_by"):
        return f"issues/{self.issues[key]['number']}/{suffix}"

    def add(self, key, title, label, state):
        number = len(self.issues) + 1
        self.issues[key] = dict(id=9000 + number, number=number, title=f"[{key}] {title}",
                                labels=[dict(name=label)], state=state, assignees=[])

    def read(self):
        return check_graph(self.plan, list(self.issues.values()), self.relationships.__getitem__)

    def test_live_identity_is_public_and_separate_from_seed(self):
        meta = dict(full_name="Zero-State-LLC/Ultimate-Surveillance-Survivor", id=1494283324,
                    visibility="public", private=False, default_branch="main")
        self.assertEqual(self.plan["visibility"], "private")
        validate = launcher["verify_repository"]
        validate(meta)
        for change in [dict(full_name="other/project"), dict(id=2), dict(visibility="private"),
                       dict(private=True), dict(default_branch="other")]:
            with self.subTest(change=change), self.assertRaises(ValueError):
                validate(meta | change)

    def test_new_public_issue_with_a_matching_title_is_outside_the_seed(self):
        self.issues["unrelated"] = dict(self.issues["U-04"], number=37, id=8007, state="closed")
        self.assertIn("U-04", self.read()["ready"])
        self.issues.pop("U-04")
        with self.assertRaisesRegex(ValueError, "U-04"):
            self.read()

    def test_graph_ready_is_not_player_acceptance(self):
        self.assertEqual(self.read(), dict(children=32, edges=69,
                                           ready=["U-04", "U-15", "U-23"], claimed=[]))
        self.issues["U-15"]["assignees"] = [{"login": "test-owner"}]
        self.assertEqual(self.read()["ready"], ["U-04", "U-23"])
        self.assertEqual(self.read()["claimed"], ["U-15"])
        self.issues["U-02"]["state"] = "open"
        self.issues["U-02"]["assignees"] = [{"login": "test-owner"}]
        self.assertEqual(self.read()["ready"], [])
        self.assertEqual(self.read()["claimed"], ["U-02"])

    def test_same_number_from_another_repository(self):
        deps = self.relationships[self.path("U-15")]
        deps[0] = dict(deps[0], id=1)
        with self.assertRaisesRegex(ValueError, "U-15"):
            self.read()

    def test_human_review_stays_reserved(self):
        for item in self.issues.values():
            item["state"] = "closed"
        self.issues["U-24"]["state"] = "open"
        self.assertEqual(self.read()["ready"], [])

    def test_admitted_extension_epic_and_fail_closed_unlisted_sub_issue(self):
        sub_path = self.path("USS-SPEC", "sub_issues")
        self.relationships[sub_path].append(dict(
            number=39, id=7011339406,
            title="[USS-DENSITY] High-density combat upgrade with MultiMeshInstance3D and VAT",
        ))
        self.assertEqual(self.read()["children"], 32)
        self.relationships[sub_path].append(dict(number=99, id=999999, title="[UNLISTED] Rogue sub-issue"))
        with self.assertRaisesRegex(ValueError, "sub_issues changed on USS-SPEC"):
            self.read()

    def test_decode_pages_handles_concatenated_gh_paginate_arrays(self):
        decode = launcher["decode_pages"]
        self.assertEqual(decode('[{"number": 1}]\n[{"number": 2}, {"number": 3}]'),
                         [{"number": 1}, {"number": 2}, {"number": 3}])
        self.assertEqual(decode("[]"), [])
        for bad in ("", "   ", '{"not": "a list"}', "[1] trailing"):
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                decode(bad)


if __name__ == "__main__":
    unittest.main()
