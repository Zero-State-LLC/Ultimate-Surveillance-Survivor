# Play and verify the private hero corridor

[Trace a legacy run through the 3D hero corridor](../.scratch/ultimate/issues/U-02.md) · A03, A04, A05, A12, A14

## Test plan

Under the [delegated engineering decisions](../specs/product.md), exercise two public seams. Verify oracle admission and replay using the original archived winning route, its two pre-choice digests and independent event and terminal SHA-256 values. Test the configured main scene with synthetic keys and viewport observations. This cannot establish physical keyboard behavior, real-time latency or independent human acceptance. No live interview was conducted.

## Scope

The [developer project](../lab/corridor/project.godot) is isolated from the title shell. It runs the [U-01 oracle](u01-oracle-and-shell.md) in a trusted local process at the archived [WF-05 route](research/wf05.md) seed. The lab has its own `ultimate-corridor-lab` profile and makes no score, save or archive writes. Keep private inputs outside the project. Do not ship this adapter with Ultimate.

The [adapter](../lab/corridor/adapter.gd) verifies the external PCK's SHA-256 before mounting it without replacement, then resolves the legacy kernel and tape resources. The legacy kernel alone advances the run. Interactive commands use its signed 16-bit axis range and choice strings. Playback uses the original commands without conversion. No v3 identities, tuning, assets, content or replay expectations change. The legacy Court overlap documented in the [baseline](research/wf01.md) remains.

## Run on Windows

Use the verified portable tools, isolated profiles and a fresh private output outside both projects as in [U-01](u01-oracle-and-shell.md). From the repository root, set `$Godot` to the absolute path to the portable console editor, `$OracleRoot` to the verified U-01 oracle output, and `$Out` to a fresh absolute output path. Start with a clean local import. Preserve process exit codes and raw logs in the output directory. Reject errors or warnings even on exit zero.

```powershell
$oracle = (Resolve-Path "$OracleRoot/Windows/SurveillanceSurvivor.pck").Path
$tape = (Resolve-Path "$OracleRoot/src/evidence/signal/20261212-0-0.tape.json").Path
$replay = (Resolve-Path tests/corridor/replay.gd).Path
$controls = (Resolve-Path tests/corridor/controls.gd).Path
New-Item -ItemType Directory -Path $Out -ErrorAction Stop | Out-Null
Copy-Item lab/corridor "$Out/src" -Recurse
& $Godot --headless --path "$Out/src" --import
& $Godot --headless --path "$Out/src" --script $replay -- $oracle $tape
& $Godot --headless --path "$Out/src" --script $controls -- --oracle $oracle
& $Godot --headless --path "$Out/src" --export-release "Windows Desktop" "$Out/Corridor.exe"
& $Godot --headless --main-pack "$Out/Corridor.pck" --script $replay -- $oracle $tape
& $Godot --headless --main-pack "$Out/Corridor.pck" --script $controls -- --oracle $oracle
Get-FileHash "$Out/Corridor.exe","$Out/Corridor.pck"
```

Launch with `& "$Out/Corridor.exe" -- --oracle $oracle`. Append `--performance` for 1080p. The run starts immediately. Move with WASD or arrows relative to the fixed camera. Space dodges. Choose a displayed upgrade with 1–3. Escape pauses or resumes. Losing focus pauses and clears movement. R retries the same seed. Q exits.

The [replay test](../tests/corridor/replay.gd) checks three passes per launch against the archived values for case 0 in [replays.json](https://github.com/Zero-State-LLC/SS-godot/blob/5cde476fc50e22828631e03174d700b4691ab15b/evidence/signal/replays.json#L1-L23). It reads a snapshot after each step, hashes the full ordered event stream, checks both pre-choice digests, verifies success at 16,397 ticks with 3,483 events and 66 HP, and rejects progress after terminal. [Synthetic input](../tests/corridor/controls.gd) checks spawn, screen-relative movement and dodge, pause, retry, focus loss, resumed neutral movement and Q. It requires an explicit PASS line and exit zero.

## Capture diagnostics

Use a separate native Windows release process for each preset. Keep capture folders empty at launch. In PowerShell, piping the native executable to `Out-Host` waits for it to finish.

```powershell
$flags = '--audio-driver','Dummy','--accessibility-driver','dummy','--','--oracle',$oracle,'--tape-file',$tape
& "$Out/Corridor.exe" @flags --capture "$Out/high" | Out-Host
& "$Out/Corridor.exe" @flags --performance --capture "$Out/performance" | Out-Host
python -B tests/corridor/test_capture.py
python -B tests/corridor/check_capture.py "$Out/high" high
python -B tests/corridor/check_capture.py "$Out/performance" performance
```

The fixed eye is 7 m east, 25 m above and 14 m along +Z from a target clamped to X 8–35 m and −Z 6–23 m. The vertical field of view is 43°. The ground transform maps legacy snapshot coordinates to `(3x/160, 0, −3y/160)` metres. Both presets use Forward+ on Vulkan and a 160×90 non-focusing preview. High renders 2560×1440 with 2× MSAA and SSAO. Performance uses 1920×1080 with both effects off.

`frames.csv` includes 60 negative-index warm-up frames, then one tick per draw for 300 frames at uncapped speed. Wall intervals run between post-draw callbacks. GPU and render CPU counters may lag. After measurement the adapter rewinds and saves 12 PNGs and `run.json` covering spawn, an attack warning, both sides of Camera contact, both choices, damage and success. Only selected poses are rendered on this pass. Omit `--tape-file` only for a static spawn preview.

The [checker](../tests/corridor/check_capture.py) verifies release metadata, selected facts, PNG headers, dimensions, distinct file hashes and sample continuity. It reports nearest-rank intervals. These are short engineering observations. Full-size focused presentation, physical input, sustained frame pacing, motion, independently judged cue alignment, audio and human review remain separate [acceptance gates](../specs/acceptance.md).

## Reproduce the integrated lab

Follow [the oracle guide](u01-oracle-and-shell.md) first. From the integration checkout run the following with the U-01 cache and fresh output paths. Omit `--capture` for headless verification. Windows packaging includes the unmodified release template and separate PCK. The packaged lab checks its external oracle before loading scripts. A wrong archive fails admission.

```powershell
python -B -X utf8 scripts/verify_corridor.py --engine ../cache --oracle "$OracleRoot/Windows/SurveillanceSurvivor.pck" --tape "$OracleRoot/src/evidence/signal/20261212-0-0.tape.json" --out "$Out" --capture
```

The [runner](../scripts/verify_corridor.py) stamps all 21 project files, including the two cast GLBs and their import settings, verifies the template, exercises actual presenters, controls, visibility, cue geometry and event retention on source and PCK, and requires all three runs per target to match. A separate [motion driver](../tests/corridor/motion.gd) renders 240 frames at alternate simulation ticks using the exported PCK as input. Run the pinned console editor with `--main-pack <lab.pck> --audio-driver Dummy --accessibility-driver Dummy --script <absolute-motion.gd> -- <absolute-oracle.pck> <absolute-tape.json> <fresh-absolute-directory> --performance`. The motion sequence has 30 frames per simulation second. PNG readback time is independent of playback time.

## Private provenance and decisions

The authoritative input pins and their source URLs are in the [build lock](../contracts/build-lock.json), [source audit](source-audit.md) and [asset decision](research/wf06.md). The reviewed project manifest in [the receipt](evidence/u02/receipt.json) binds the following stable IDs to exact source and derived SHA-256 values. Project paths are relative to [the original lab sources](../lab/corridor/). Keep the receipt with its Git revision.

| ID | Creator, source and use | Derivation, rights and decision |
|---|---|---|
| uss-lab-street-001 | Codex for the private Ultimate project, `street.gd` | Original batched geometry, shader, lettering and lights. The legacy rectangle array is read at runtime. No real map or imported models. Private project use. |
| uss-lab-cast-001 | Codex for Ultimate, `models.gd` and `cast.gd` | Original procedural courier, animation, fictional opponents, cue meshes and decals. Derived in memory at launch. Private project use. |
| uss-lab-hud-001 | Codex for Ultimate, `overlay.gd` | Original layout and vector drawing. Uses the engine fallback font. No external font files or media. Private project use. |
| uss-lab-app-001 | Codex for Ultimate, `main.gd`, `adapter.gd`, scene, Godot-generated UIDs and project presets | Original orchestration and read-only projection. Imported and exported with the pinned Godot editor. Private project use. |
| uss-lab-engine-001 | Godot contributors, [4.7.2 source](https://github.com/godotengine/godot/tree/4.7.2-stable) | Unmodified Windows release template. [MIT license](https://github.com/godotengine/godot/blob/4.7.2-stable/LICENSE.txt), [contributors](https://github.com/godotengine/godot/blob/4.7.2-stable/AUTHORS.md) and [third-party notices](https://github.com/godotengine/godot/blob/4.7.2-stable/COPYRIGHT.txt) accompany the local executable. |
| uss-lab-reference-001 | Zero State private [pinned oracle](https://github.com/Zero-State-LLC/SS-godot/tree/5cde476fc50e22828631e03174d700b4691ab15b) | External unchanged Windows PCK. Only verification and capture require the separate original tape. Neither input is bundled in Ultimate. Internal comparison use only. |

Integration decision under the [delegated contract](../AGENTS.md) admits these sources to the private development lab only. Earlier art, source masters, datasets and audio remain quarantined. No claim of commercial clearance, public license or developer signature. The lab has no soundtrack or effects mix. No audio acceptance is implied.

## Integration review and results

Engineering candidate based on `fc9af2076d412cd15d4bf4bc7bfd30de221d6291`. The verified lab PCK is `88c629e4f9a5fba9bdd147d78345d8898d81b668c1a77ba835c68092e41db429`. Each of three runs per target reached successful extraction after 16,397 simulation ticks and 3,483 ordered events with 66 HP. [Source](evidence/u02/source-replay.txt) and [pack](evidence/u02/pack-replay.txt) matched both protected choice checkpoints and the original endpoint. The comparison seed is fixed. The new recipe and future gameplay upgrades belong to a separate version.

| Export on RTX 5060 Ti | Interval in ms, p50 / p95 / p99 / maximum | Raw observations |
|---|---|---|
| High | 10.481 / 30.188 / 40.017 / 55.972 | [Samples](evidence/u02/high/frames.csv) and [poses](evidence/u02/high/run.json) |
| Performance | 2.157 / 3.693 / 4.809 / 26.452 | [Samples](evidence/u02/performance/frames.csv) and [poses](evidence/u02/performance/run.json) |

Windows 11 x64, NVIDIA 621.24, Godot 4.7.2 Forward+ Vulkan. One short run per preset. The 160×90 preview presents a full internal viewport. Three hundred consecutive intervals measure only the opening segment. Keep the slowest frame. These runs do not qualify a full-size display, warm gameplay, thermal behavior, audio, input latency or any release threshold. [Command receipts](evidence/u02/commands.json) replace absolute locations with placeholders.

### Standards

Independent review flagged incomplete warning geometry, lost simultaneous hits, repeated scale constants and missing provenance. The adapter now owns the conversion constant and reads display geometry from the pinned kernel. The panel preserves concurrent sources, including in the [synthetic failure regression](evidence/u02/synthetic-failure.png) with two simultaneous damage types. The attribution and scope are above.

### Spec

Independent review found missing or undersized attack markers, impacts disappearing between frames and no check for occlusion restoration. The updated [runner checks](../tests/corridor/warnings.gd) cover ranges, the three projected lanes, travel limits, cover, simultaneous damage and terminal feedback. The [cutaway test](../tests/corridor/street_test.gd) exercises the courier, patrol and camera without moving the wall. [Earlier failing probes](evidence/u02/regressions.txt) are preserved. Both reviewers rechecked the corrections. The counts were three initial findings on each axis, with warning geometry the highest priority in both.

The corridor remains a preliminary engineering candidate. Human review, physical controls, the A14 scoring cards and the sustained A15 runs are outstanding. Do not admit district expansion on the basis of these samples.

## Repeat and local handoff

The first High sample exceeded the 16.67 ms p95 and 22.22 ms p99 targets. After recording motion, a second launch of the same release pack gave p95 **2.661 ms** and p99 **3.122 ms**. All twelve state digests matched at the recorded ticks. See the [repeat receipt](evidence/u02/repeat.json), [raw frames](evidence/u02/high-repeat/frames.csv), [states](evidence/u02/high-repeat/run.json) and [adapter-wide load](evidence/u02/high-repeat-gpu.txt). The earlier result remains in the record. The short samples vary with system conditions. The local Play.cmd selects Performance by default. Neither profile has passed the sustained or visual gate.

The [motion ledger](evidence/u02/motion.csv) covers 240 distinct images at ticks 0 through 478. The silent local 1920×1080 H.264 sequence was verified at 30 fps, duration 8 s, SHA-256 `e8fe08a4966fd42f86728f527fb7c89001770280f588139c26bfb3066841e127`. Use the separate readback command above and encode the numbered frames at 30 fps. It shows early movement, camera contact and combat. The complete run is in the state and event receipts.
