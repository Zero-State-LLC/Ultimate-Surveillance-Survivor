# Civic Relay

A five-stop traversal trial for [movement](u04-movement.md) and [district streaming](u15-districts.md). The courier starts at the Residential Wedge and must touch the gold marker in each district in order. Cross the first bridge toward Transit Cut, turn into Service Seam, cross to Civic Plaza and finish in Grid Junction. Dodge when the bar is ready. Your first move starts the clock. Beat your best time in the current session.

The standalone lab uses only this repository's public sources and the locked Godot tools. It uses its own `ultimate-relay-test` profile, contains no legacy pack and writes no score, ranking or replay. It leaves the main title, comparison build and other profiles alone. The five stops exercise the four permanently open Standard links. Progression, combat and surveillance encounters remain separate work.

## Controls

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Move | WASD or arrows | Left stick or D-pad |
| Dodge | Space | A |
| Pause or resume | Escape or Enter | Start |
| Restart | R | Y |
| Sound | M | Back |
| Quit | Q | B on pause or completion |

Losing focus pauses the game. Release movement and press resume to continue. The five diamond indicators fill in order. The number next to the arrow is the horizontal distance to the beacon. Clips for footsteps, dodge, beacon and finish are synthesized at launch. The completion card shows the elapsed time and session best.

## Build from this branch

Use Python and the pinned [archive cache](u01-oracle-and-shell.md) with the matching editor and export templates. The [build script](../scripts/verify_relay.py) stages only the required files from the three components. Opening the lab subdirectory alone skips composition. Run from the repository root with a fresh output path.

```sh
python3 -B scripts/verify_relay.py --engine ../cache --out ../relay-01
```

Launch `Windows/CivicRelay.exe` on Windows x64 or `Linux/CivicRelay.x86_64` on a suitable Linux x86_64 desktop. Keep the matching `.pck` beside it. The default is Performance. Append `-- --high` for higher district detail. The two unsigned exports are for internal engineering evaluation. Physical controls and graphical Linux play need independent checks.

## Evidence and limits

### Reproducible exports

The first clean Windows and Ubuntu exports agreed on the five splits, but their PCK hashes differed. The [file inventory](../tests/relay/contents.gd) narrowed the difference to the compiled scene. Godot had assigned an ID to the root node during export. [The scene](../lab/relay/main.tscn) now stores the original Windows node ID, 91300421. Two fresh exports reproduced the original pack byte for byte.

The [Ubuntu workflow](../.github/workflows/validate-plan.yml) compares the targets to each other and checks both against the Windows receipt. It also compares the engine version, build driver, input hashes and test results. After changing the course, rebuild on Windows, review the new `relay.json` and update the [receipt](evidence/relay/windows.json) with the corresponding evidence. Platform executables use different native templates.

### Gameplay checks

The [Windows receipt](evidence/relay/windows.json) binds the project, presenter and gameplay scripts to SHA-256. Source, Windows pack and Linux pack each passed the [streaming tests](../tests/districts/stream_test.gd), [route](../tests/relay/test_route.gd) and [control tests](../tests/relay/test_controls.gd). An initial immediate-exit test exposed retained audio players. Shutdown now drains pending mix commands before releasing playback. Six consecutive control checks passed after the change.

The archived course uses seed `20261212`. The scripted runner takes 3,359 simulation ticks with checkpoint splits at 54, 907, 1,725, 2,541 and 3,359. The [frame ledger](evidence/relay/frames.json) covers nine 1080p views from a separate Windows executable run. Its state digest matched the headless checks. This confirms a reproducible scripted route. It cannot establish real player experience, sustained timing, mix quality or [Gate 1](../specs/acceptance.md). The district lab remains isolated from shipping content.
