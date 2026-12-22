# Continue Ultimate Surveillance Survivor

Read [AGENTS.md](AGENTS.md), [GOAL.md](GOAL.md), the [runbook](docs/agents/runbook.md), specs, source pins, [Wayfinder decisions](wayfinder/MAP.md) and [candidate 001](contracts/candidate-001.md). The project repository is public. Keep restricted comparison inputs private. Daniel delegated design and architecture choices. Upgrade all mechanics under the versioned contracts and pursue the Earth Online visual benchmark through real-time Godot 3D.

## Active development

[PR #55](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/pull/55) merged the Civic Seam R6 source into `main` as `2d8e300` ([hosted CI](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/actions/runs/50953650040) PASS).
Start from the [R6 handoff](docs/agents/civic-r6-handoff.md). A15 at 1080p Performance and every human, device,
audio, signing and release gate are open. The entries below predate R6.

[PR #37](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/pull/37)
merged `integration/ultimate` into `main` (`563d554`, push CI `49983726700` PASS) on explicit owner authorization while
retaining `integration/ultimate` for ongoing work; [PR #48](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/pull/48)
(`6c29c92`, push CI `50003963548` PASS) added root [`LICENSE`](LICENSE) (`LicenseRef-ZeroState-Commercial`, clearing A16) and optimized 1080p Performance VAT/HordeMesh pacing.
Keep #24 open until genuine human evidence is recorded. #26 now has playable
[operations](docs/operations.md) inside the isolated encounter. Local bests
require verified playback. External release, optional Authenticode signing, physical gamepad, and
human qualification gates stay open.

## Earlier playtest build (Commercial-Cleared Private RC `6c29c92`, before R6)

See [`docs/release-candidate.md`](docs/release-candidate.md), [`docs/density-qualification.md`](docs/density-qualification.md), and [handoff.md](handoff.md) for the full A01–A20 / Gate 1–3 manifest, native Windows RTX 5060 Ti benchmarks, crash-recovery evidence, and remaining owner gates.

Start the private encounter from `uss-builds/civic-seam-commercial-final/zip1/CivicPulse-Windows-x64.zip` (extracted to a clean offline Windows x64 directory). The existing game shell remains separate pending Gate 1 (`#24`).
Matching Windows and Linux packs at `6c29c92` have SHA-256 `a93e857cc47a6fb55b9f73ef88eb25509dda5be41fc88aa8fde21be649c1ce68` (`497,884` bytes).
Two independent commercial Windows x64 ZIP exports (`--channel release --license-id LicenseRef-ZeroState-Commercial`) matched byte-for-byte at SHA-256 `87b8666b44d5ce96967a31d9a77d1fdf9c7235824c95fa1a17045d2cd666f87b` (`109,911,690` bytes) and passed `scripts/audit_package.py --require-commercial-clearance` (`commercial_release_cleared: true`, `0` failures, `0` release blockers).
Native Windows x64 execution (space+Unicode offline launch, replay parity, 6 NTFS `TerminateProcess` crash boundaries, downgrade/return rollback to `750c2c8`, and exclusive RTX 5060 Ti Vulkan `1.4.357` Forward+ baseline + density A15 benchmarks) all **PASSED**. Blinded single-build review packets (`0` leaks) sit in `uss-builds/civic-seam-commercial-final/review-packet/{gate1-corridor,ten-card-kit}/review/`. Physical controller hardware (`#28` A02), genuine independent human reviews (`#24` Gate 1, `#33` A14/A20, `#30` pacing), and optional Windows Authenticode signing (`#31` A17) remain open.

*(Historical playtest progression notes from `0590fcf`–`750c2c8` retained below for lineage.)*

Interrupt Quit by switching applications. Returning should require two fresh confirmations.

Start the private encounter from its executable. The title now offers
Settings. Exercise mouse selection at both sizes, save and reopen, and
check hazard-specific retry advice. The existing game shell remains
separate. The playable study uses Godot 4.7.2 on Linux x86_64.
Prior checkpoint `750c2c8` matching Windows and Linux packs have SHA-256
`a97f81f8dc711d4e61682e8fb1c33f6e9efff035d74427a7d1c60abe3056c080`
(retained in `uss-builds/return-focus/` as the verified rollback build).

The [courier clearance replay](tests/art/clash.gd) checks the design-space
bounds of all living enemies with feet on screen over 8,440 simulation
ticks. Before this change the Standard labels crossed the courier 289
times. Enlarged plates overlapped one another 98 times. The current headless
replay found neither issue and no clipped plates. Compare native frames
7740 and 17740 at identical simulation time and both text sizes. The
geometry test covers one route and does not certify visual quality.

Frame 17740 at 0590fcf showed the enlarged Daemon plate covering the
safe center. Sampling the inner rim at 32 points found 3 standard and
173 enlarged plate intersections. Reserving the projected opening removed
all observed intersections. Check the dashed center while dodging.

The preceding 0590fcf High Linux headless soak matched all nine receipts
over 35 minutes with zero engine errors. Investigate the 978.173 ms
update in Transit Exit run six between ticks 10008 and 10256. The
five-second sample does not identify the cause. Keep A15 open.

A profile path containing a parent segment exposed a Godot directory
listing mismatch. Generation discovery now uses the global path of the
archive. Test with `python3 -B tests/archive/profile_path.py godot Linux.pck`
on Linux. The regression failed before the fix and passed on both new packs.
The [timing probe](tests/balance/relay_probe.md) measured 290 relay-open
ticks too late to complete a disruption across 12 scripted Blackout runs.

A sustained Linux test exposed HUD polygon errors on return routes.
The current pack clips enemy panels outside the viewport. Verify with
`python3 -B tests/load/soak.py Linux.pck --window` and run again with
a fresh JSON output path in place of `--window` for a full soak.
See the [eight-run comparison](tests/load/soak.md) for the fixed pack at 59b2771.
The [Grid Junction cues](docs/grid-daemon.md#interrupt-timing-and-escape)
now retire the relay marker when the hold cannot finish. Compare native
frames 7720 and 7740. Check the two command paths in tests/daemon/run.gd
for the same tick with and without hold progress. Existing replay digests
and tuning stay fixed.

The [full #30 grid](tests/balance/README.md) finished all 7,200 attempts.
Blackout had 273 wins in 2,400 tries. All 24 builds extracted with zero
and all Cameras in the separate 48-route check at d0bbc1a. Three needed
the alternate strategy. Do not count these selected successes as extra
grid wins. Next measure unaided play at Grid Junction before tuning.
The [earlier hosted interface run](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/actions/runs/49095661817)
matched the earlier pack at d0bbc1a. Linux headless completed a second
eight-operation soak with no engine errors. The reference Windows GPU,
physical controller, independent usability and rights checks remain open.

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
rehearsal, tutorial and remapping tests. Earlier pack bd22c8a has a
[load comparison](tests/load/README.md) under #29. Use the
[soak procedure](tests/load/soak.md) for the current encounter.
For #31 use `scripts/private_desktop.py` with a verified editor
and template. No release approval or hardware claim accompanies the ZIP.

Check `integration/ultimate` ([PR #48](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/pull/48) / hosted Actions)
for current hosted results. Use the [operator procedure](docs/review-packet.md) for
future independent human review. Keep measurements private until anonymized.

## Resume the live project

1. Use the [resume guide](docs/agents/resume.md). Verify the public origin `Zero-State-LLC/Ultimate-Surveillance-Survivor`, the clean integration tip and [open pull requests](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/pulls). Publication is complete. Keep the historical comparison packs and unapproved media private. Skip the PowerShell bootstrap and leave main intact.
2. Validate the plan and read [Wayfinder #1](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/issues/1) and [implementation #2](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/issues/2). All seven initial decisions have evidence. The validator prints the initial work list. Check live assignments, labels, blockers and resolution comments before claiming the next tickets.
3. Review the [historical reference and title](docs/u01-oracle-and-shell.md), [legacy corridor](docs/u02-run.md), [world compiler](docs/u03-recipe.md), [movement](docs/u04-movement.md), [Civic Relay](docs/civic-relay.md) and [platform assessment](docs/u23-platforms.md). The district trial is an isolated engineering target pending Gate 1. Refresh the queue before acting. Use the new kernel for ongoing gameplay, preserve historical digests and keep unapproved content outside the title.
4. Load the pinned Matt Pocock skills and supporting references. Use Wayfinder for decisions, then implement-spec, to-tickets, TDD and code-review for delivery. Use separate read-only reference checkouts at the recorded pins. Preserve previous SS repositories. Keep admitted source inputs separate from distribution artifacts.

## Execution

Assign independent ready tickets to fresh subagents in separate worktrees where supported. Keep one integration owner. Use Linux for engineering and headless checks with verified inputs. Use Windows for native graphics, physical controls, timing, shutdown and package verification. Record measured evidence and limits. Continue independent work while a lane waits. Follow [acceptance](specs/acceptance.md) for human, device and rights gates. Keep district expansion pending human review. No public release, signing, unapproved spending or automatic merge. Work toward a verified private candidate.
