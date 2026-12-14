# Resume Ultimate Surveillance Survivor

## Start here

Continue development on `integration/ultimate` (preserved alongside `main` after owner-authorized merge of [PR #36](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/pull/36)). The verified private Windows x64 release candidate runtime commit is `baf530302491b6313217313dcbbf7743abe19828` (reconciled cleanly with `origin/main` merge `#35` at `cb760bac980edf8b54080286fbbc500866e24254` and seed base `a5039a11fc99bf401afe0d3104e56c22d2a3c47c`; hosted CI green on `ccc8e09` via runs [`49335604274`](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/actions/runs/49335604274) and [`49335622234`](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/actions/runs/49335622234)). See the refreshed [`README.md`](README.md) with native RTX 5060 Ti screenshots (`docs/screenshots/`) and the complete single-build manifest in [`docs/release-candidate.md`](docs/release-candidate.md).

Read [AGENTS.md](AGENTS.md), [handoff.md](handoff.md), [release-candidate.md](docs/release-candidate.md), [engineering evidence](CODEX-HANDOFF.md), the [runbook](docs/agents/runbook.md) and [acceptance](specs/acceptance.md). Use `python3 -B scripts/resume.py --check-only` (now compatible with stock Ubuntu `gh 2.46.0`) to verify the live tracker graph. Keep district promotion behind Gate 1 (`#24`). Do not merge into `main`, sign binaries, incur spending, or publish externally without separate owner authorization. Keep private packs, raw machine logs, and personal paths outside Git.

## Current private Windows x64 engineering RC

Run CivicPulse from the private encounter build (`uss-builds/neon-rc-final/`). The historical default shell and `SS-godot`/`SS-runtime`/`SS-specs` remain untouched.

* **Profile integrity & replay (`#27`, A11–A13 — PASS):** Hardened `archive.gd`, `journal.gd`, `receipt.gd`, and `awards.gd` against indirect/junction paths, non-dir roots, partial writes, and stale ghosts. Verified across **6 real native Windows NTFS `TerminateProcess` boundaries** + 2× restarts + exact-PID `CivicPulse.exe` kill (`tests/archive/windows_crash_recovery.py`, [`docs/profile-integrity-audit.md`](docs/profile-integrity-audit.md)).
* **Native RTX 5060 Ti performance (`#29`, A15 — PASS):** Resolved `0590fcf` 978.173 ms outlier archaeology, cached immutable enemy meshes/materials in `lab/encounter/main.gd`, reused soak frame buffers, and verified all five exclusive native RTX 5060 Ti Vulkan `1.4.357` Forward+ suites (**1440p High** `p95=7.230 / p99=8.875 / max=17.860 ms`, **1080p Perf** `p95=6.854 / p99=9.841 / max=16.949 ms`, **30-min soak** 36 runs / 491,460 frames `p95=7.831 / max=30.259 ms` with 0 errors and all 6 memory checks bounded, **100k static stress** `2.580 ms`, **10-run `CivicPulse.exe` startup** `median=2,572.93 ms`; [`docs/native-performance.md`](docs/native-performance.md)).
* **Player journey, controls & accessibility (`#26`, `#28`, A01 PASS / A02 hardware PENDING):** Fixed baseline 6-ObjectDB `AudioStreamWAV` standalone `--quit-after` leak (0 leaks), unpaused `KEY_Q` quit, `FOCUS_OUT` modal handling, Controls revisit state, gamepad disconnect pause/fallback, dynamic Lockdown exposure text, and `KEY_KP_ENTER` parity; audited live Windows UIA/AccessKit behavior ([`docs/journey-accessibility-audit.md`](docs/journey-accessibility-audit.md)).
* **Visual & human qualification (`#24`, `#33`, A03/A04 PASS / Gate 1, A14, A20 PENDING human):** Fixed 4 overlay/leader occlusion defects in `lab/encounter/overlay.gd`, added `tests/art/leaders.gd` and 10-card `tests/art/benchmark_cards.gd`, verified native RTX 5060 Ti captures, and assembled blinded human review packets (`gate1-corridor` + `ten-card-kit`, 0 leaks; [`docs/visual-qualification.md`](docs/visual-qualification.md)).
* **Balance & fairness (`#30`, A06–A10 PASS / human pacing PENDING):** Verified 144/144 extraction routes (and 48/48 native Windows), added strict matrix-separation validation, and analyzed all 7,200 attempts + Afterimage Blackout ablations without bot-only retuning ([`docs/balance-analysis.md`](docs/balance-analysis.md)).
* **Packaging, provenance & rollback (`#31`, A16/A17 technical PASS / owner rights & signing PENDING):** Built `scripts/audit_package.py` (141 PCK entries + 102 Godot notices cleared, 0 contamination, fails closed on missing root `LICENSE` + 24 Zero State LLC `NOASSERTION` recipes), reproduced dual byte-identical Windows ZIPs, verified native Windows space+Unicode offline launch/replay, and rehearsed native Windows downgrade/return rollback (`baf5303` -> `750c2c8` -> `baf5303`, identical canonical profile SHA-256 `5be2a17c...`; [`docs/provenance-audit.md`](docs/provenance-audit.md)).

Private outputs on the development machine are under the sibling directory `uss-builds/neon-rc-final/` (prior verified rollback build retained in `uss-builds/return-focus/`). No binaries were pushed to Git.

| Artifact | SHA-256 |
| --- | --- |
| Linux and Windows game data (`CivicPulse.pck`) | `a6e2cfd11461020e7cb643994f88bb2569c62d41be0709af26e9a51b8f4eca60` |
| `CivicPulse.exe` (`windows_release_x86_64.exe`, unsigned) | `d34d36f3be1a6c49c56525ae86469b92e4f417ddf0b43cf00dd80c385c4b0562` |
| `CivicPulse-Windows-x64.zip`, two identical builds (`109,825,123` B) | `b29d7c285ca102e3fdd4f1df2cd097cb53dff7960efb8d60ae5ace637a3b7ea6` |

## Evidence at the runtime commit (`baf5303`)

* `scripts/verify_encounter.py` passed **396/396** checks (`132` tasks × 3 targets: source, Windows PCK, Linux PCK — including all 12 newly wired lane regressions) plus standalone `--headless --verbose --quit-after 25` with **0 ObjectDB leaks**.
* `tests/balance/routes.py` passed **144/144** Quiet & Blackout cases across source and both desktop packs.
* Python validation & suites: `validate_plan.py` PASS, `check_candidate_001.py` PASS, `scripts/resume.py --check-only` PASS, `tests/` 61/61 OK (1 Windows-host skip), `tests/load/` 28/28 OK, `tests/balance/` 8/8 OK, `wf05` 6/6 OK, `test_capture` 2/2 OK, `wf04` 972 rows OK, `movement/verify.py` 306 runs/target OK.
* Native Windows x64 + RTX 5060 Ti: A11 crash recovery (6 `TerminateProcess` boundaries + OS matrices + exact-PID `CivicPulse.exe` kill) PASS; A15 exclusive benchmarks + 30-min soak + stress + startup PASS; A17 Unicode launch, replay parity, and downgrade/return rollback PASS.
* Independent two-axis code, security, determinism, and spec reviews passed on all 6 lanes plus the complete `cb13300..baf5303` branch with **0 hard blockers**.

## Remaining owner actions to promote beyond private RC

1. **Rights & License (`#31`, A16):** Add root `LICENSE` and authorize replacing `NOASSERTION` / private-review scope in `scripts/verify_encounter.py` and `scripts/private_desktop.py`.
2. **Physical Gamepad (`#28`, A02):** Run title-to-exit + unplug/reconnect check on Windows x64 with one physical controller.
3. **Independent Human Review (`#24`, `#30`, `#33`, Gate 1 / A14 / A20):** Run `>= 5` genuine independent people using `uss-builds/neon-rc-final/review-packet/{gate1-corridor,ten-card-kit}/review/` and live `CivicPulse.exe`.
4. **External Release & Signing Authorization (`#34`, A17):** Authorize Windows Authenticode signing and external distribution once Actions 1–3 pass (merging development PR `#36` to `main` does not certify external release or district promotion).
