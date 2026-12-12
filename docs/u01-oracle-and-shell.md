# Run the historical oracle and the Ultimate title screen

U-01 / #10 · A12, A17, A18 · private engineering builds

The [Ultimate project](../game/project.godot) starts at Title and exits through the focused Exit button, Enter, Escape or normal window close. It uses `user://` under `ultimate-v3`. It does not open earlier stores, create a run, record a score or require the oracle. The seven-point mark is decorative. The game tree contains only the new scene, script, script UID, settings and export preset. All probes live outside `res://`.

## Offline inputs

Windows verification uses [CPython 3.14.10](https://www.python.org/downloads/release/python-31410/) x64 and its standard library. The runner checks the reported version, interpreter executable SHA-256 and loaded `python314.dll` SHA-256 against the local WF-01 host in [the build lock](../contracts/build-lock.json). A mismatch rejects the Windows run. This verifies the measured binaries without independently verifying an installer signature or pinning every library file. CPython is a developer tool under the [Python Software Foundation license](https://docs.python.org/3/license.html). The shell does not bundle it.

- Both commands use the Godot 4.7.2 stable [editor and templates](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable). Under `../cache`, keep `Godot_v4.7.2-stable_win64.exe.zip` and `Godot_v4.7.2-stable_export_templates.tpz` intact. The runner extracts its own portable editor and only the Windows release templates into each new output directory. It checks archive SHA-512, Windows member SHA-256 and editor version. It never runs an editor found on PATH.
- Only the oracle needs the private GitHub ZIP of [SS-godot at 5cde476](https://github.com/Zero-State-LLC/SS-godot/tree/5cde476fc50e22828631e03174d700b4691ab15b), saved as `../ss-godot-pin.zip`. Use the WF-01 archive whose SHA-256 begins `5660dee42e5a`. A regenerated archive with different bytes requires an explicit provenance review. Keep the original pin and historical fixtures intact.
- Linux x86_64 hosts can exercise the same commands with Python 3.10+ and `Godot_v4.7.2-stable_linux.x86_64.zip` from the same distribution. Its SHA-512 comes from the cached 4.7.2 distribution checksum list. This path targets the Windows PCK and omits executing the Windows binary. Linux remains unverified. The receipt labels its interpreter `compatibility-only` and records the local version and executable hash. Cross-host differences fail the oracle comparison.

## From the Ultimate repository root

Use a fresh directory for each output. Existing runs are protected. The two shell builds below are independent of the oracle.

```text
python scripts/validate_plan.py
python -m unittest discover -s tests -v
python -X utf8 scripts/verify_build.py shell --engine ../cache --out "artifacts/local/Title 01 街"
python -X utf8 scripts/verify_build.py shell --engine ../cache --out artifacts/local/title-02
python -X utf8 tests/check_shell.py "artifacts/local/Title 01 街" artifacts/local/title-02
python -X utf8 scripts/verify_build.py oracle --engine ../cache --source ../ss-godot-pin.zip --out artifacts/local/oracle
python -X utf8 tests/check_oracle.py artifacts/local/oracle
```

Launch `artifacts/local/title-02/Windows/Ultimate.exe` on Windows with `Ultimate.pck` beside it. This is a developer smoke build. Keep all output private. It contains an extracted toolchain and, for the oracle, the private source copy and historical data. No network, editor installation, signing credentials or prior SS checkout are needed.

## What a pass establishes

- The [runner](../scripts/verify_build.py) admits only the five files named in `game_files`. It excludes the editor cache and rejects extra files, linked inputs and Windows reparse points before import. Add new runtime files to the manifest only with provenance review. The runner imports each staged project, exports an unsigned Windows x86_64 release and verifies the executable against the locked release template. It rechecks every staged source file before writing `receipt.json`. Each subprocess has a separate profile. `sources.json` records SHA-256 per input. `runs.jsonl` gives phase, command, working directory, elapsed time, exit status and log hash. Timeouts and launch failures preserve the error and available log bytes with a null exit status. Treat raw paths as private.
- The [external smoke driver](../tests/shell_smoke.gd) launches the configured main scene from source and then from the new PCK via `--main-pack`. It verifies the actual user directory, focused Exit button and shutdown on synthetic Enter and Escape in separate processes. Windows also starts the actual release executable headlessly for eight frames. The [repeat check](../tests/check_shell.py) compares the two packs. The first exports differed because the scene lacked persistent node IDs. Persisting the five IDs and the script UID made the clean exports agree.
- The oracle unpacks the exact archive into `src/`. The pinned architecture audit inventories the project. The frozen Godot-only trace driver checks the four historical vectors in `legacy-traces/`. Three of those vectors stage completion. This does not run Swift. The pinned Signal runner checks the 39 original tapes three times each against source and the separately launched fresh pack. Both `source-replays/verified.json` and `pack-replays/verified.json` must match the archived results, including ordered events, terminal digests and trigger counts. The runner checks the historical pack and canonical result hashes. The [independent check](../tests/check_oracle.py) matches WF-01 trace names, tick counts and full SHA-256 values after CRLF to LF normalization. None of these checks issues an Ultimate replay identity.

## Shutdown diagnostics

For both editions the [close driver](../tests/check_shutdown.gd) sends the window-close notification to the configured title scene on source and PCK. It fails if the scene stays open. A separate `--headless --verbose --quit-after 8` test forces shutdown on source, PCK and the actual Windows executable. The release template ignored the external script in exploratory tests, so graceful close on the executable remains unverified. These checks use fresh processes and inspect both combined stdout/stderr and the engine's own log. A zero exit can still contain a failure.

WF-01 recorded an intermittent forced-exit defect with four leaked audio instances and two resources, `ambience_civic_seam.wav` and `music_explore.wav`. The oracle records that exact diagnostic set as `historical_defect` under `shutdown` in the receipt. No other diagnostic set receives this exception. Graceful close and every Ultimate path reject those diagnostics. A single clean forced-exit observation does not resolve the historical issue.

## U-01 observations and limits

On the tested Windows host, both targets reproduced all 117 records, 2,144,358 ticks and 424,770 events per target. The four separate historical traces totalled 911 ticks. The tested Ultimate shell exported identically into two different directories, one containing spaces and Unicode. These hashes identify the U-01 observations only.

| Artifact | SHA-256 |
| --- | --- |
| Historical Windows PCK | `d8e6b8f691f46cf0929ac3cb2da2015e081c5ee88b8ed1cc3c8a74b456bedf4c` |
| Canonical historical results | `7e8045da82f6e22f569c9ace1a97c4d2f8eb0d5ec2e62131a4baa8c83fe8e3f2` |
| Ultimate title PCK | `c918426f1c0f8cb40fdb99b73df9e1c9d74dce71411e6ddc5e8fe7af7990a210` |

The [source audit](source-audit.md), [asset policy](asset-policy.md) and [ADR 0001](adr/0001-baseline.md) govern reuse. Godot is the unmodified [MIT-licensed engine](https://github.com/godotengine/godot/blob/4.7.2-stable/LICENSE.txt) with bundled dependency notices. No SS assets or scripts entered Ultimate. Distribution, full attribution packaging, independent review, graphics and performance, native controls, archive recovery, gameplay and cross-architecture qualification remain open under [acceptance](../specs/acceptance.md).
