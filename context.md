# Resume Ultimate Surveillance Survivor

## Start here

Continue on `integration/ultimate` in [PR #36](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/pull/36). The last runtime change is `750c2c801bbcea3272c77560459f91c81f8f418b`. This checkpoint adds handoff information. Fetch and verify the current remote tip, PR checks, assignments and dependency graph before editing. Preserve local changes. The old PR #35 and the original frontier are historical.

Read [AGENTS.md](AGENTS.md), [handoff.md](handoff.md), [engineering evidence](CODEX-HANDOFF.md), the [runbook](docs/agents/runbook.md) and [acceptance](specs/acceptance.md). Use the pinned Pocock revision in AGENTS.md. Use the GitHub connector if local CLI authentication fails. Check hosted validation for the live graph. Do not bootstrap or recreate issues. One integration owner, separate worktrees and one writer per file. The owner authorized development ahead of review. Genuine human evidence remains required. Keep work isolated pending #24. No merge into main, signing, paid work or release. Keep private packs, machine logs and personal paths outside Git.

## Current player build

Run CivicPulse from the private encounter build. The historical default shell is separate. The game opens at dusk in Residential Wedge, advances through twilight into night on simulation ticks and offers Field training, Quick, Standard, UTC Daily, history and settings. [Controls](docs/operations.md) and [comparison](docs/survival-comparison.md) explain the flows and current design choices.

* `0590fcf` keeps enemy plates and enlarged damage labels away from the courier. Its rendered frame 17740 exposed a remaining overlap with the Daemon's clear center.
* `33f0672` reserves the projected inner ring. The 8,440-tick regression went from 3 standard and 173 enlarged intersections to zero at sampled rim points. Inspect 7740 and 17740 at matching simulation time on the latest successful hosted render.
* `750c2c8` cancels pending Quit on focus loss. New regressions cover fresh and unavailable profiles, empty history, failed settings save, keyboard navigation and simulated pad confirmation. The focus test failed before the fix. Timers measure process readiness and synthetic menu event dispatch separately.

Private outputs on the development machine are under the sibling directory `uss-builds/return-focus/`. Use the hashes to identify builds when resuming elsewhere. Rebuild using handoff.md. No binaries were pushed.

| Artifact | SHA-256 |
| --- | --- |
| Linux and Windows game data | `a97f81f8dc711d4e61682e8fb1c33f6e9efff035d74427a7d1c60abe3056c080` |
| CivicPulse-Windows-x64.zip, two identical builds | `244c3b5c6e382f5b600a4b75df3c8453d8ab90cb105f7b67191af828a31a1a70` |

## Evidence at the runtime commit

* Pinned Godot 4.7.2 on Linux passed 120 checks per target across source and both desktop data packs. The local matrix ran 357 checks and the session-only case ran separately on all three via the same build runner. All 354 prior results were unchanged. The hosted suite includes all 360. Compare the latest CI result with the runtime commit before accepting the branch.
* `python3 -B tests/balance/routes.py "$RECORD" --workers 3` passed 48 Quiet and Blackout cases on each target, with unchanged digests. This requires flat pack copies as described in handoff.md. The earlier 7,200-attempt study showed a Blackout balance risk. Do not tune from bots alone.
* Plan and candidate validation passed. Python discovery ran 37 tests with one Windows-only skip, plus 15 load tests and three balance report and route tests. The local GitHub CLI could not authenticate for resume. Hosted validation succeeded on the runtime commit. Local editor TCP listener creation was sandbox-blocked during otherwise successful exports.
* Native Linux headless startup passed. The ten-launch median to READY was 515.285 ms. The private ZIP passed Unicode extraction, CRC and hash checks. Linux rollback from 750c2c8 to 33f0672 and back used disposable profile copies. Both receipts, preferences, Arc Loom, verified tape and full profile digest survived. No native Windows result follows from loading its data on Linux.
* The 0590fcf Linux High soak completed nine operations and 122,865 commands over 35 minutes with matching replay digests and no engine errors. A 978.173 ms update in the sixth run, Transit Exit ticks 10009–10256, is unresolved. Twelve unpaced replays across two presets and two builds did not reproduce it. A diagnostic soak on 33f0672 separates polling, advance and presentation. Check #29 for its outcome and the private `uss-builds/focusring/` evidence. The timer excludes rendering and frame pacing.

## Resume order

1. Check [PR checks](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/pull/36/checks) for the newest head. New pushes supersede in-flight jobs. Inspect actual software Vulkan frames 1740, 1741, 1730–1732, 7740 and 17740. Compare the opening and nighttime HUD against the preceding capture. Record failures and correct them before promotion.
2. Follow the [ranked backlog](handoff.md#prioritized-backlog). Prioritize #27 interrupted writes, #29 native timing and #31 rights and package qualification. Preserve the failed timing observation. Confirm reference hardware, input devices and independent reviewers are genuinely available before claiming their results.
3. Track #24, #26–31, #33 and #34 through [implementation parent #2](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/issues/2). Leave human and device gates open until documented. No distribution rights for project originals have been established. Keep the public repository clean.
