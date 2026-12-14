# Ultimate Surveillance Survivor engineering handoff

## Project context and definition of done

Zero State LLC is building a solo desktop survival game for players who enjoy route planning and replayable builds under pressure. The primary target is Windows x64. Linux x86_64 hosts development and automated qualification. Use the private engineering channel only. No public release, production deployment, paid services, legacy uploads or main merge. No fixed shipping date is assumed.

The [glossary](GLOSSARY.md), [architecture](specs/architecture.md), [contracts](contracts/interfaces.md), [art direction](specs/product.md) and [20 acceptance gates](specs/acceptance.md) govern implementation. See [README.md](README.md) (with native RTX 5060 Ti screenshots), [current engineering notes](CODEX-HANDOFF.md), [desktop comparison](docs/survival-comparison.md) and [live issues](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/issues/2). PR #36 merges `integration/ultimate` into `main` on explicit owner request while retaining `integration/ultimate` and keeping external release gates open.

Done requires a first-time player to start training offline, break contact, dodge, upgrade, complete or lose a run and understand retry. Quick, Standard and UTC Daily must survive pause, focus loss, retry, exit, restart, receipt verification and recovery. Keyboard, mouse and controller must remain usable at both text sizes from dusk through night. Evidence for every gate includes the build identity and relevant commands, actual rendered runs, independent human decisions and native device records. Review deferral permits isolated development only.

## Run and verify

Use Git, authenticated GitHub CLI, Python 3 and the exact Linux Godot 4.7.2 editor ZIP and export TPZ specified in [build-lock](contracts/build-lock.json). Set ENGINE to their directory. RECORD must name a new directory outside the checkout.

```sh
python3 -B scripts/resume.py --check-only
python3 -B scripts/validate_plan.py
python3 -B scripts/check_candidate_001.py
python3 -B -m unittest discover -s tests -v
python3 -B -m unittest discover -s tests/load -v
python3 -B scripts/verify_encounter.py --engine "$ENGINE" --out "$RECORD"
"$RECORD/Linux/CivicPulse.x86_64"
python3 -B tests/load/startup.py "$RECORD/Linux/CivicPulse.x86_64" --runs 10
godot --headless --fixed-fps 60 --main-pack "$RECORD/Linux/CivicPulse.pck" --script "$PWD/tests/load/title_latency.gd" -- --home
```

Select Field training, then Quick. Follow [controls](docs/operations.md). Use a disposable profile for corrupted archive tests. The launch probe isolates HOME and XDG paths. The script runner in the last command expects pinned Godot on PATH. The locked build uses a portable editor. Sandbox restrictions can prevent the local GitHub CLI check and editor listener. Verify remote state separately and check the hosted validation job.

The study stages source through scripts/verify_encounter.py. The kernel owns commands, state and events. The encounter in lab/encounter/main.gd connects input, mode selection, read-only presentation and the asynchronous journal. home.gd owns title confirmation. overlay.gd projects labels in 1920 by 1080 design coordinates. Keep the legacy shell separate while #24 is open.

## Evidence and decisions (Private RC `baf5303`, pack `a6e2cfd1...`, ZIP `b29d7c28...`)

See [`docs/release-candidate.md`](docs/release-candidate.md) for the complete A01–A20 & Gate 1/2/3 manifest.

* Function and reliability. `verify_encounter.py` passes **396/396** checks (132 tasks × source, Windows PCK, Linux PCK) plus standalone `--quit-after 25` with **0 ObjectDB leaks** (fixing the baseline 6-ObjectDB `AudioStreamWAV` leak in `main.gd`). All 6 native Windows NTFS `TerminateProcess` write boundaries, Windows/Linux OS matrices, and exact-PID `CivicPulse.exe` termination pass (`tests/archive/windows_crash_recovery.py`, [`docs/profile-integrity-audit.md`](docs/profile-integrity-audit.md)). No server or online login is required.
* UX & visual qualification. Four enemy-plate / leader-line occlusion defects were fixed in `lab/encounter/overlay.gd` (`tests/art/leaders.gd`) and verified on native RTX 5060 Ti captures (`stop-7740`, `stop-17740`, `stop-1732`) plus the 10-card `tests/art/benchmark_cards.gd` suite ([`docs/visual-qualification.md`](docs/visual-qualification.md)). Live Windows UIA/AccessKit inspection confirmed screen-reader navigation is unsupported and documented honestly ([`docs/journey-accessibility-audit.md`](docs/journey-accessibility-audit.md)). Blinded Gate 1 and 10-card/A20 human packets are ready in `uss-builds/neon-rc-final/review-packet/`; genuine independent human review (`>= 5` participants) and a physical gamepad hardware pass remain OPEN.
* Performance (A15 — **PASS** on reference Windows 11 x64 + RTX 5060 Ti 16 GB, Vulkan `1.4.357` Forward+). Exclusive Phase 2 benchmarks on pack `a6e2cfd1...` measured **1440p High** `p95=7.230 / p99=8.875 / max=17.860 ms`, **1080p Perf** `p95=6.854 / p99=9.841 / max=16.949 ms`, **30-min soak** (36 runs / 491,460 frames) `p95=7.831 / p99=10.300 / max=30.259 ms` with 0 hitches `>50 ms`, 0 engine errors, and all 6 memory growth checks bounded, **100k static stress** `2.580 ms`, and **10-run literal `CivicPulse.exe` startup** `median=2,572.93 ms` (Linux headless standalone median `415.521 ms`, title latency `p95=24 µs`). Both the historical `0590fcf` 978.173 ms outlier archaeology and the initial pre-fix soak failure on `cc9f6fa1` are preserved in [`docs/native-performance.md`](docs/native-performance.md).
* Security, packaging & rollback. Dual reproducible Windows ZIPs (`b29d7c28...`, `109,825,123` B, 7 entries, valid CRCs) passed `scripts/audit_package.py` engineering audit (141 PCK entries reconciled, 102 Godot notices cleared, 0 contamination/secrets), native Windows space+Unicode offline launch & replay parity, and native Windows downgrade/return rollback (`baf5303` -> `750c2c8` -> `baf5303`, identical canonical profile SHA-256 `5be2a17c...`, [`docs/provenance-audit.md`](docs/provenance-audit.md)). Project originals remain `NOASSERTION` with missing root `LICENSE`, and `CivicPulse.exe` remains unsigned pending separate owner authorization.

## Prioritized remaining backlog (External / Owner Gates Only)

| Order | Owner issue and outcome | Remaining external gate |
| --- | --- | --- |
| P0 | #31 clear project rights & signing | Owner commits root `LICENSE`, authorizes replacing `NOASSERTION` / private-only scope, re-runs `audit_package.py --require-commercial-clearance`, and authorizes Windows Authenticode signing. |
| P1 | #24 and #33 independent human qualification | Run `>= 5` genuine independent people with `uss-builds/neon-rc-final/review-packet/{gate1-corridor,ten-card-kit}/review/` + live `CivicPulse.exe` (Gate 1, A14 `>= 85/100`, critical `>= 4/5`, 0 blockers; A20 `>= 4/5` unaided comprehension). |
| P1 | #28 physical gamepad verification | Connect a physical controller on Windows x64 and complete menu-to-exit + unplug/reconnect check (A02 hardware). |
| P1 | #30 unaided human pacing playtest | Measure real human Quick/Standard duration and Blackout tactical clarity before any versioned tuning (`uss-rules-002`). |
| P2 | #34 external release & signing promotion | Authorize Windows Authenticode signing and external release publication once P0/P1 owner gates pass (development PR `#36` merge to `main` does not certify external release). |

*(Autonomous engineering tickets `#27` A11–A13 and `#29` A15 now have full native Windows hardware closure on `baf5303`.)*

## Private packaging and recovery

The package checker expects flat reference packs. In the fresh locked build directory, stage copies without replacing existing files.

```sh
cp -n "$RECORD/Windows/CivicPulse.pck" "$RECORD/Windows.pck"
cp -n "$RECORD/Linux/CivicPulse.pck" "$RECORD/Linux.pck"
```

Use `python3 -B scripts/private_desktop.py --record "$RECORD" --godot "$EDITOR" --template "$TEMPLATE" --out "$NEW_DIR"` with the locked editor, extracted Windows x64 release template and fresh output. Compare two independent ZIP hashes. Store archives and local diagnostic logs outside Git. For monitoring, retain exit status, sanitized engine error counts, timing distributions and receipt digest comparisons locally. No automatic upload.

For rollback, keep each verified build intact in a separate directory (prior verified `750c2c8` retained in `uss-builds/return-focus/`). Close the game, preserve the current profile, and first launch the prior verified build against a disposable profile copy. Compare history, awards and replay verification with the baseline. If compatibility fails, stop and preserve both copies. Never overwrite a newer profile. Native Windows downgrade and return rollback (`baf5303/a6e2cfd1` -> `750c2c8/a97f81f8` -> `baf5303/a6e2cfd1`) passed with identical canonical profile SHA-256 `5be2a17c...`, Arc Loom unlock, and verified 12,165-position playback.
