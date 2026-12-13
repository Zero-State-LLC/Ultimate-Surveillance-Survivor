# Resume development on the public repository

The [Wayfinder map](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/issues/1) and [implementation issues](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/issues/2) are live. The seed manifest retains its original private visibility field. The repository is now public. The PowerShell bootstrap and the frontier printed by `validate_plan.py` describe the original seed. Skip publication when resuming.

## On a Linux development machine

Use a Linux-native development directory. Use a separate checkout for Windows captures. Start one integration owner at a time. Python 3.10+, Git, an authenticated GitHub CLI, and a signed-in Codex CLI are needed for the full launcher. Check the two identities locally with `gh auth status --hostname github.com` and `codex login status`. Never paste credentials into prompts.

With the [launcher](../../scripts/resume.py) saved as `Start-Ultimate.py` in the parent development directory, run:

```sh
python3 Start-Ultimate.py
```

For a checkout already on `integration/ultimate`, use:

```sh
python3 scripts/resume.py --directory .
```

Add `--check-only` to inspect GitHub without cloning, updating a checkout or starting Codex. The script verifies the public repository identity, seed tree, 34 seed tickets, open triage labels, both parents, all 32 child links, all 69 blocking links and the integration ref. It compares GitHub database IDs on each relationship and reports the live unassigned frontier. A changed plan, a reclassified ticket or an unexpected link requires reconciliation with the owner of that change.

For a full launch the script creates a fresh checkout or updates a clean one by fast-forward only. HTTPS access uses the current GitHub CLI login for those Git commands without changing global helpers. It rejects unrelated origins, extra push targets, a moved tip, an unrelated history, a divergent integration branch or uncommitted work. Preserve any local changes. Use a fresh `--directory` if another branch or machine is active. The checkout must pass the local plan checks before interactive Codex starts with the [execution instructions](runbook.md). No bootstrap writes, force pushes, credentials in command arguments, billing changes or automatic merges.

## Evidence boundaries

Use Linux for development, deterministic tests and headless builds when the local inputs pass admission. Use native Windows for Windows-specific graphics, input, sustained timing, shutdown and packaging evidence. Interactive play, hardware, licenses and release authority remain explicit [acceptance gates](../../specs/acceptance.md). An unavailable hosted runner does not invalidate local evidence or turn it into a hosted pass.

The launcher was exercised on Windows using the live graph snapshot, offline Git objects, simulated network calls and a recorded launch invocation. The Linux workflow runs engine and test commands. Interactive Codex and WSL require their own verification.
