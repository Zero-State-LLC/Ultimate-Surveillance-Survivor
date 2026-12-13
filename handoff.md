# Ultimate Surveillance Survivor engineering handoff

## Project context and definition of done

Zero State LLC is building a solo desktop survival game for players who enjoy route planning and replayable builds under pressure. The primary target is Windows x64. Linux x86_64 hosts development and automated qualification. Use the private engineering channel only. No public release, production deployment, paid services, legacy uploads or main merge. No fixed shipping date is assumed.

The [glossary](GLOSSARY.md), [architecture](specs/architecture.md), [contracts](contracts/interfaces.md), [art direction](specs/product.md) and [20 acceptance gates](specs/acceptance.md) govern implementation. See [current engineering notes](CODEX-HANDOFF.md), [desktop comparison](docs/survival-comparison.md) and [live issues](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/issues/2). PR #36 targets main from integration/ultimate and remains under development.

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

## Evidence and decisions

* Function and reliability. The [focus test](tests/art/first_use.gd) reproduced a stale Quit after an app switch. The title now cancels it on focus loss. The [session-only test](tests/access/session_only.gd) opens an invalid profile, browses empty history, changes settings, sees a failed save and returns through keyboard navigation. Both are registered for source and two packs. No server or online login is required. Slow-network states do not apply to local play.
* UX. Check hosted software Vulkan frames 1740 and 1741 for title and settings, 1730 through 1732 for training, 7740 and 17740 for the same boss hit. A filled row and arrow indicate selection in place of a thin focus ring. Computed foreground contrast for #06141f against #79ffda and #ffc768 is 15.19 and 12.08 to one. This covers two solid fills only. Inspect layout shift, loading feedback and disabled states under real display scaling. Browser CLS does not apply. Desktop has no default touch UI or 44pt touch claim. Screen reader support and general WCAG AA remain unverified. The external Chris Ashby reference was absent on this host.
* Performance. For pack a97f81f8 the native Linux headless median to READY was 515.285 ms across ten fresh profiles, range 509.202–523.819 ms. For 1,000 synthetic title inputs per pack, p95 dispatch took 27 µs on Linux data and 24 µs on Windows data, both on Linux. Rendering, hardware input, warm file caches and contention limit interpretation. On 0590fcf a 978.173 ms update exceeded the steady-state target. Twelve uncapped Transit Exit replays across two builds and two presets matched both digests. The maximum in ticks 10009–10256 was 10.529 ms. Cause remains unknown.
* Security and release. The private Windows package contained seven expected entries with valid CRCs and 109,816,343 unpacked bytes. Tool and source hashes matched. The project asset license remains NOASSERTION. A full dependency, secret and redistribution review remains outstanding. No hosted authentication or telemetry service is part of this build.

## Prioritized backlog

| Order | Owner issue and outcome | Acceptance and verification |
| --- | --- | --- |
| P0 | #27 protect saved progress through interruption | Force close during a write on Windows, restart twice and compare accepted receipts, unlocks and settings with the last valid generation. Exercise failed writes and recovery on a disposable copy. |
| P0 | #29 isolate the long update | Capture scheduler, disk, CPU, GPU and frame data on reference Windows during repeated Standard extractions. Meet A15 for both presets and the sustained run. Keep outliers. |
| P0 | #31 qualify package and rights | Resolve each unlicensed record, audit dependencies and package contents, reproduce twice and verify launch and rollback on a clean x64 device. |
| P1 | #24 and #33 obtain independent judgments | Run the [benchmark protocol](docs/benchmark-protocol.md) and record genuine Gate 1 results before district promotion. |
| P1 | #26 and #28 verify first play and all modes | Observe unaided training, keyboard focus, controller reconnect, high contrast, screen reader behavior, both text sizes, loading and error recovery. Require A02 and device evidence. |
| P1 | #30 measure build diversity | Contrast human route and pacing results with the [automated grid](tests/balance/README.md). Evaluate Blackout failures before retuning. |
| P2 | #34 assemble private candidate | Bind all gate receipts to a single build, rehearse rollback and obtain authorization before distribution. |

## Private packaging and recovery

The package checker expects flat reference packs. In the fresh locked build directory, stage copies without replacing existing files.

```sh
cp -n "$RECORD/Windows/CivicPulse.pck" "$RECORD/Windows.pck"
cp -n "$RECORD/Linux/CivicPulse.pck" "$RECORD/Linux.pck"
```

Use `python3 -B scripts/private_desktop.py --record "$RECORD" --godot "$EDITOR" --template "$TEMPLATE" --out "$NEW_DIR"` with the locked editor, extracted Windows x64 release template and fresh output. Compare two independent ZIP hashes. Store archives and local diagnostic logs outside Git. For monitoring, retain exit status, sanitized engine error counts, timing distributions and receipt digest comparisons locally. No automatic upload.

For rollback, keep each verified build intact in a separate directory. Close the game, preserve the current profile, and first launch the prior verified build against a disposable profile copy. Compare history, awards and replay verification with the baseline. If compatibility fails, stop and preserve both copies. Never overwrite a newer profile. Native Windows rollback remains untested.
