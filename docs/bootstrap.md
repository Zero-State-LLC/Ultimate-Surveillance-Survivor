# Bootstrap and publication

The chat environment can read/write existing GitHub repos but exposes no create-repository operation and has no authenticated `gh`. Therefore the remote is NOT created, no live GitHub issue exists, and no code has been pushed. The bundle is a local, verified planning repository seed, not a running game. Execute the script from an authenticated development machine with Git, GitHub CLI and Python 3.10+. It creates a private repository in Zero-State-LLC if absent. No token is printed or embedded. Git may need configured author identity and appropriate org permission.

```sh
python scripts/validate_plan.py
python scripts/bootstrap.py --dry-run
python scripts/bootstrap.py --publish
```

The script checks private repo identity and clean state. It initializes and commits only this seed tree if no Git history exists, creates the new remote when absent, pushes main without force, creates labels, publishes the Wayfinder map and decision children, then the implementation spec issue and tickets. It uses real issue IDs for native dependencies/sub-issues; body links remain visible if the API cannot create a native relation. It does not change branch protection, org settings, existing SS repositories or public visibility. On failure it stops with diagnostics; rerun safely after fixing permission or CLI. For an existing remote, use a verified clone with exact origin and clean status; never use force push. The script deliberately does not overwrite unrelated preexisting history. Local Markdown is the fallback if GitHub access is unavailable.

## After bootstrap

Install/load the pinned Pocock skills with your harness (see docs/source-audit.md); verify exact pin and required skill files. Run the Goal prompt in docs/agents/runbook.md. The first executable work is the Wayfinder evidence frontier (baseline, upstream admission, engine, performance protocol, provenance). `plan.json` distinguishes these from implementation tickets. Do not mark all design/prototype decisions done simply because docs exist. The coding agent can adapt tuning and decisions under delegated permission; empirical gates remain open. No public release from this script.

## Windows launcher

`Start-Ultimate.ps1` performs validation, publication and read-only remote verification before launching Codex. It does not configure credentials, change organization policy or publish an existing SS repo. Use `-NoCodex` to stop after remote verification. `CODEX-HANDOFF.md` is the portable prompt. PowerShell and live GitHub publication require testing on the authenticated Windows host.
