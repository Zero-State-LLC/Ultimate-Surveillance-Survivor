# U-23 · Platform admission

[Issue 32](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/issues/32) · [A02, A15 and A19](../specs/acceptance.md) · 12 December 2026

**Decision.** Continue Windows x64 development. Linux x86_64, macOS and iPhone remain unsupported for players. The additional targets can enter separate verification without delaying Windows. None has a release approval.

## Hosted Ubuntu run

The [Linux receipt](evidence/u23/linux.json) comes from [the hosted Ubuntu run](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/actions/runs/49025151133/job/150795876753) at [765bf87e](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/commit/765bf87e7e81578a70273c352318c42d7730a2b4). All 19 phases succeeded. The native Linux x86_64 executable started headlessly and exited cleanly. On both hosts, each platform pack matched its counterpart by SHA-256. The same job verified all 300 recipes against the Windows export. Neither running the editor with a foreign pack nor inspecting a ZIP demonstrates native gameplay on the target.

The Windows standalone engine log recorded a completed load of `res://main.tscn`. The first Linux run validated process startup. Subsequent hosted runs also require the explicit scene-load marker. Native graphical sessions and physical devices remain outstanding.

## What ran on the Windows host

The [source inventory](evidence/u23/sources.json) identifies the [U-03](u03-recipe.md) title and world compiler at `fe2be3d297aad6720c56eada877b8152bacff11f`. This test launches the title, so there is no gameplay seed. The [receipt](evidence/u23/platforms.json) records 19 successful jobs on Windows 11 x64, Godot 4.7.2 and pinned Python 3.14.10. All startup checks used headless mode. The probe requested no code signing or notarization.

| Target | Observed in this run | Still required |
| --- | --- | --- |
| Windows x64 | Exported the release EXE and pack. The EXE loaded the title and exited after eight frames. The editor exercised source and PCK focus, synthetic Enter and Escape, window close and forced exit. | Actual play on physical keyboard and gamepad, sound, accessibility, full-size graphics and sustained pacing. |
| Linux x86_64 | Exported a standalone binary with the pinned template hash and a PCK identical to the Windows PCK. Loaded the pack in the Windows editor and exercised both exit keys. | Test windowing, input, rendering, audio and storage on a native graphical desktop. |
| macOS arm64 and x86_64 | Exported a ZIP. Checked its CRCs, bundle ID, both architecture tags and focused exit in its extracted PCK on Windows. | Verify the app on target hardware, identify the executing architecture, check distribution requirements separately and collect native evidence. |
| iPhone | The pinned template archive includes an iOS template. No Xcode project or installed phone build. | All iPhone evidence below, including separately authorized signing and physical device tests. |

The [raw observations](evidence/u23/observations.json) preserve each included log as a string with its original line endings. Two close probes record hashes only because their logs include local paths. The [regression checks](../tests/test_platforms.py) compare the included log and inventory hashes to the receipt. Full logs stay in the isolated output. Timings in the receipt are process durations.

### Findings

- Windows and Linux packs share SHA-256 `aaf1e5bb81575802c5bbdac87de28e9681a25f55d8dda27aae86895a570370c6`. Matching pack bytes say nothing about graphics, complete gameplay or cross-architecture replay. The [Windows binary check](u01-oracle-and-shell.md) uses the pinned unmodified template.
- The first universal macOS export exited 1 because ETC2/ASTC import was disabled. The [driver](../scripts/check_platforms.py) enables it only in the staged copy, reimports, exports and restores the original input bytes. This produced a distinct Mac pack. All staged source hashes matched afterward. Keep the [macOS export and signing process](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_macos.html) separate from the Windows workflow.
- The [Residential Wedge](u02-run.md) shows why desktop support still needs testing. The 1440p High rendering p95 was 30.188 ms then 2.661 ms. Performance measured 3.693 ms at 1080p. Those 300-frame samples used a small preview. The first High run exceeded 16.67 ms. No full-window or 30-minute claim follows.

## Repeat the engineering checks

Use the [locked archive cache](../contracts/build-lock.json) from [U-01](u01-oracle-and-shell.md) with both the host editor ZIP and full export templates TPZ. Run from a clean checkout on native Windows x64 or Linux x86_64. Choose an unused directory outside the cache and game. No network or prior game is needed once the cache exists.

```sh
python -B -m unittest discover -s tests -p test_platforms.py
python -B scripts/check_platforms.py --engine ../cache --out ../platform-check-01
```

The driver verifies both archive SHA-512 values before extraction, uses portable tools and per-command profiles, and writes `platforms.json` only after successful cross-exports, matching host startup and staged-input verification. The Linux invocation directly executes the Linux release binary and skips the Windows executable. The [phase checks](../tests/test_platforms.py) reject missing native evidence, duplicate phases, the wrong host and failed jobs. The script prints the receipt. Keep the cache, profile, absolute-path logs and exported apps out of Git. No change to project settings, [candidate 001](../contracts/candidate-001.md), gameplay or replay IDs is needed.

## Device admission plan

1. **Desktop.** On every advertised OS and architecture record the exact build, device, graphics driver, display, preset and native launcher. Verify clean install, offline startup, isolated storage, pause on focus loss, gamepad reconnect, remap, captions and 200% text. Repeat golden replays three times from source and export and compare ordered events and state under A12. Use the [benchmark protocol](benchmark-protocol.md) and retain full-size native frame, CPU, GPU and memory traces through the 30-minute soak. Set target-specific budgets before qualifying additional hardware. Preserve the Windows A15 thresholds.
2. **Phone build.** Use a Mac with Xcode and the matching Godot template per [Godot's iOS export guide](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_ios.html). Obtain explicit signing authorization separately. Record device model, OS, build ID, rendering method, feature support and signing outcome without credentials. Install to a physical iPhone. Record untested combinations as unsupported.
3. **Phone controls and interruption.** Verify safe areas, readable HUD and touch-only movement, dodge, upgrades, pause and exit. Exercise concurrent touches, cancellation, a phone interruption, background/foreground, lock/unlock and audio route changes. Check neutral input on resume, paused authority, archive recovery, no duplicate actions and controller transitions.
4. **Phone visuals and thermal behavior.** Compare registered fields, cover, warnings and attribution on matched motion captures and replay digests. [WF-03](research/wf03.md) tested the Mobile renderer on Windows only. Check actual phone materials, shadows, cue legibility and feature fallbacks. Record ambient conditions, battery mode, thermal state, frame percentiles, memory and hitch counts through repeated runs and sustained play. Verify that quality changes preserve all tactical facts. Keep unsupported status until native evidence and independent review are recorded.

## Test plan

Under the [delegated platform and build seam](../specs/product.md), exercise exported packages and verifiable receipts. A successfully exported package or one loaded on a different host cannot establish native launch. A native headless launch can check startup and forced exit only. [A02, A15 and A19](../specs/acceptance.md) require independent input, sustained graphics and native-device evidence. No interview or device approval is implied.
