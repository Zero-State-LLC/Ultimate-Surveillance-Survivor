# Continue Ultimate Surveillance Survivor

Read [AGENTS.md](AGENTS.md), [GOAL.md](GOAL.md), the [runbook](docs/agents/runbook.md), specs, source pins, [Wayfinder decisions](wayfinder/MAP.md) and [candidate 001](contracts/candidate-001.md). The project repository is public. Keep restricted comparison inputs private. Daniel delegated design and architecture choices. Upgrade all mechanics under the versioned contracts and pursue the Earth Online visual benchmark through real-time Godot 3D.

## Active development

[PR #36](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/pull/36)
continues on integration/ultimate. The owner deferred review for development.
Keep #24 open until genuine evidence is recorded. #26 now has playable
[operations](docs/operations.md) inside the isolated encounter. Verify the
current PR job and mode receipts. Local bests require verified playback. The remaining device and human gates stay open.

## Current playtest

Start the private encounter from its executable. The title now offers
Settings. Exercise mouse selection at both sizes, save and reopen, and
check hazard-specific retry advice. The existing game shell remains
separate. The playable study uses Godot 4.7.2 on Linux x86_64.
Matching Windows and Linux packs have SHA-256
`794d4b9ff1f303bb6dca97864534db5a0cc7b0af21201f11dbbd079c11676499`.
Two private ZIP exports produced
`630ee0d0d6474def0196887ce137e13caed86b27337b6520e3c5c64102536109`.
Local import and export reported a sandbox-denied editor TCP listener.
Native Linux headless startup and Unicode extraction with Linux Godot
passed. Windows execution, a physical controller and release rights are open.

A sustained Linux test exposed HUD polygon errors on return routes.
The current pack clips enemy panels outside the viewport. Verify with
`python3 -B tests/load/soak.py Linux.pck --window` and run again with
a fresh JSON output path in place of `--window` for a full soak.
See the [eight-run comparison](tests/load/soak.md) for the fixed pack at 59b2771.
The follow-up changes only Settings help and the enlarged setup backdrop.

Keep the original #30 grid independent of the
[alternate Blackout route](tests/balance/alternate.md).
Use `python3 -B scripts/balance_report.py grid.jsonl` after all 7,200
attempts have finished. Only use `--seeds N` on a copy of the first
72 × N complete rows. The report rejects mixed manifests and counts
matching builds that achieved the route objective. The earlier grid uses
the staged game from local dev/full-play at b9244c9. Do not append from
a newer game to that file.

## Residential trace

Read the [current study and evidence](docs/residential-trace.md) for closed #14 and #16 and the [network exercise](docs/residential-trace.md#network-practice) for closed #15. [Squad practice](docs/squad-practice.md) integrates #17 and #20 in the isolated build. Hosted Patrol 002 passed at 7da9a9c. Both #17 and #20 closed. [Workshop](docs/workshop.md) integrates all six #18 paths. #18 closed after source and desktop pack verification. [District Contracts](docs/district-contracts.md) integrates #19. #19 closed after integrated tests and independent review. [Grid Daemon](docs/grid-daemon.md) adds #21 and the second Standard milestone. #21 closed after the six integrated routes. [Authority Court](docs/authority-court.md) closed #22 after [desktop exports and native motion capture](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/actions/runs/49039749679). The [three extraction routes](docs/extraction.md) closed #23 after [native verification](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/actions/runs/49042566336). [Review preparation](docs/review-packet.md) separates anonymous cards from operator metadata. No person has certified Gate 1 in this checkpoint. [Seven live district windows](docs/u15-districts.md#seven-playable-windows) are isolated from the title pending Gate 1. [Cue review](docs/cue-review.md) records #25 controls, checks and native captures. Check the latest run of the active integration PR and live assignments before taking a lane. The original movement course, title and district review remain separate.

## Evening lighting · #24

The owner requested a dusk start with a continuous transition to night. Use
[the new timing and capture guide](docs/u15-districts.md#dusk-through-night)
for the encounter build. The earlier daylight packet at 573c496
predates this change. Refresh the independent review materials from the same
build as the playable session. [PR #35](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/pull/35)
merged the development builds at cb760ba. That merge did not certify the
district trial or authorize a release. The current branch improves courier
visibility during close contact and distinguishes Camera edges from neon paving.
Compare the new cards with [the first evening run](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/actions/runs/49054801759).

## Verification and continuation

The owner deferred review for ongoing work. #24 remains isolated pending real
human evidence. #26 has paired Quick, Standard and Daily completions. For #27
and #28 read [the operation guide](docs/operations.md). Exercise the archive,
rehearsal, tutorial and remapping tests. The current private study pack
bd22c8a has a [load comparison](tests/load/README.md) under #29. Rerun
`scripts/balance.py` on its matching staged game with the same JSONL file
to resume #30. The full grid uses `--shard 0/1`. Reject mismatched source
fingerprints. For #31 use `scripts/private_desktop.py` with a verified editor
and template. No release approval or hardware claim accompanies the ZIP.

Check the current [integration PR](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/pull/36)
for hosted results. Use the [operator procedure](docs/review-packet.md) for
future independent human review. Keep measurements private until anonymized.

## Resume the live project

1. Use the [resume guide](docs/agents/resume.md). Verify the public origin `Zero-State-LLC/Ultimate-Surveillance-Survivor`, the clean integration tip and [open pull requests](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/pulls). Publication is complete. Keep the historical comparison packs and unapproved media private. Skip the PowerShell bootstrap and leave main intact.
2. Validate the plan and read [Wayfinder #1](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/issues/1) and [implementation #2](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/issues/2). All seven initial decisions have evidence. The validator prints the initial work list. Check live assignments, labels, blockers and resolution comments before claiming the next tickets.
3. Review the [historical reference and title](docs/u01-oracle-and-shell.md), [legacy corridor](docs/u02-run.md), [world compiler](docs/u03-recipe.md), [movement](docs/u04-movement.md), [Civic Relay](docs/civic-relay.md) and [platform assessment](docs/u23-platforms.md). The district trial is an isolated engineering target pending Gate 1. Refresh the queue before acting. Use the new kernel for ongoing gameplay, preserve historical digests and keep unapproved content outside the title.
4. Load the pinned Matt Pocock skills and supporting references. Use Wayfinder for decisions, then implement-spec, to-tickets, TDD and code-review for delivery. Use separate read-only reference checkouts at the recorded pins. Preserve previous SS repositories. Keep admitted source inputs separate from distribution artifacts.

## Execution

Assign independent ready tickets to fresh subagents in separate worktrees where supported. Keep one integration owner. Use Linux for engineering and headless checks with verified inputs. Use Windows for native graphics, physical controls, timing, shutdown and package verification. Record measured evidence and limits. Continue independent work while a lane waits. Follow [acceptance](specs/acceptance.md) for human, device and rights gates. Keep district expansion pending human review. No public release, signing, unapproved spending or automatic merge. Work toward a verified private candidate.
