# Build and verify Creator SDK 0.1

Use the private integration branch. The ordinary title-shell preset does not include Creator Studio. Use a fresh sibling folder for every output below. Keep each editor import isolated and run the GPU checks sequentially. These Windows commands assume the exact portable editor and templates from `contracts/build-lock.json` with the `_sc_` marker next to the editor, CPython 3.14.10 x64 and the original sample in the extracted Windows folder. The builder checks both the executable and library hashes. See [the character guide](characters.md) to regenerate the mesh in Blender 5.3.0.

## Export and inspect

```powershell
$editor = (Resolve-Path ../engine/Godot_v4.7.2-stable_win64_console.exe).Path
$art = (Resolve-Path ../Windows/Blender).Path
$cap = Join-Path $art Breakwater.glb
python -B scripts/validate_plan.py
python -B scripts/check_candidate_001.py
python -B tests/sdk/test_schemas.py -v
python -B scripts/sdk/build.py --editor $editor --out ../candidate
python -B scripts/sdk/native.py prepare --editor $editor --cap $cap --dist ../candidate/Windows --out ../examples
python -B scripts/sdk/package.py --build ../candidate --art $art --out ../delivery
python -B scripts/sdk/package.py --check ../delivery/USS-Creator-SDK-Windows-x64.zip --out "../Offline check 港"
```

`native.py prepare` writes the six stock starters to `Templates` and four stock template kits to `Kits`. These are templates. The independently authored examples are built separately, as described in [Creator examples](#creator-examples).

The generated `game/src/game` and `studio/src/game` directories are separate disposable Godot projects. Both consume the same parser, admission, compiler and presentation code. The builder canonicalizes newlines and assigns stable script UIDs before import. Each `build.json` identifies repository bytes, staged bytes, template and PCK hashes. Its `audit.json` reconciles every packed resource with the reviewed inputs. Build twice into different directories to check repeatability. All work occurs outside the checkout. No editor cache or original music module is needed in the distribution. The private edition stages a silent interface. Nonmusical cues and captions remain available.

## Headless Studio

Use an absolute file path when invoking the GUI executable from automation. The following example waits for each process and reads its log. Run it from the repository root after extracting the candidate.

```powershell
$studio = (Resolve-Path "../Offline check 港/Windows/CreatorStudio.exe").Path
$cli = (New-Item -ItemType Directory -Path ../cli).FullName
$log = Join-Path $cli result.log
function Invoke-CreatorStudioCheck([string[]]$Options) {
    & $studio --headless --log-file $log -- --sdk @Options | Out-Host
    Get-Content -LiteralPath $log
    if ($LASTEXITCODE -ne 0) { throw "Creator Studio returned $LASTEXITCODE" }
}
$project = Join-Path $cli harbor.json
$kit = Join-Path $cli city.usskit
Invoke-CreatorStudioCheck @("doctor")
Invoke-CreatorStudioCheck @("new", "harbor", $project)
Invoke-CreatorStudioCheck @("validate", $project)
Invoke-CreatorStudioCheck @("pack", $project, $kit)
Invoke-CreatorStudioCheck @("validate", $kit)
Invoke-CreatorStudioCheck @("probe", "harbor")
```

Templates are `harbor`, `compact`, `standard`, `player`, `enemy` and `boss`. Cook a rigid part with `cook PLAYER.json PART.glb head OUTPUT.json` after setting your source credit. For a ready-to-cook input use `Templates/Breakwater Courier.json` together with `Blender/Breakwater.glb`. All file writes need a writable destination. The final line beginning `USS_SDK ` contains a JSON result. A rejected project returns exit 2 with a code, severity, field and remedy. The probe launches the sibling game with a disposable test record, advances twelve ticks, exits and checks the return ticket. Use F5 for a full interactive playtest.

## Creator examples

[`sdk/examples`](../../sdk/examples/README.md) holds two independently authored kits, the **Lantern Locks** city and the **Lamplighter Courier**. They are creator source: project JSON and a procedural part script. Build them with the exported Creator Studio command line into folders outside the checkout, then play them in the exported game.

```powershell
python -B scripts/sdk/creator.py --dist ../candidate/Windows --out ../creator-a
python -B scripts/sdk/creator.py --dist ../candidate/Windows --out ../creator-b
python -B scripts/sdk/native.py examples --dist ../candidate/Windows --kits ../creator-a/kits --out ../example-proof
```

Each `creator.py` run validates both sources and generates `lantern.glb` with `lantern.py`. It cooks the part on the chest socket, packs both kits and validates the packages. Every command is a separate `CreatorStudio.exe --headless -- --sdk` process with its own empty profile. The run stops unless the city package is exactly the committed project. The courier package must be the committed project plus the cooked part, which carries the GLB's SHA-256. `build.json` records the kit and part digests and `cli.jsonl` keeps every Studio result. Two builds must match byte for byte.

`native.py examples` runs the proof journey in the exported game with the kits from `--kits` instead of the bundled templates. It passes the folder in `USS_SDK_REVIEW_KITS` to the disposable profile. The game first inspects a tampered copy, a changed name under the old digest, and must show the `checksum` diagnostic without installing it. It then installs both files through the content page's `inspect_file()`, enables them and starts **Custom Quick** from Play. `LOADED` lines report what the live operation built: the district names in the operation info the HUD reads, the street tiles of the custom recipe (one per surface, so seven) and the courier's palette, shape, part socket, part digest and the triangles the part adds to the courier mesh. The SDK test pilot completes the run. The proof then updates the courier, rolls back, removes and reinstalls the city, replays the run and removes both kits, as in the stock proof. The stock proof's oracle does not apply to this city. `tests/sdk/example_city.gd` runs the same project through the public operation in source and pack, and the gate requires the native `EXTRACTED` digest to match. `inputs.json` names the external kit digests.

## One-line gate

```powershell
python -B scripts/verify_sdk.py --editor $editor --out ../sdk-gate
```

The gate runs the schema tests, the offline example tests in `tests/test_sdk_examples.py` and a fresh build. It regenerates the Blender cap sample, or takes `--cap` with an existing `Breakwater.glb`; either must have the documented digest. Then it runs the SDK suite in source and pack, `native.py prepare`, the Headless Studio commands above and the `--observed` schema comparison. Two example builds follow, then the tamper check, the stock native proof and the examples proof. The tamper check changes one declared value in each example kit under its old digest: a district height in the city and a part vertex in the courier. `validate` must exit 2 with code `checksum`. The example digests must differ from every stock template kit and frozen fixture. The `LOADED` lines must match the committed sources and the generated part. `verify-sdk.json` lists each step with its result and duration. Python steps log to `logs/`. Studio commands log under `cli/logs`, `examples-a/logs`, `examples-b/logs` and `tampered/logs`, and each folder's `cli.jsonl` keeps the exit code and result of every command. The last line is `PASS SDK verify ...`, or `FAIL SDK verify` with the step and reason. Characters the console cannot print are escaped. The exit code is 0 or 1.

## Regression and recovery

```powershell
python -B scripts/sdk/test.py --editor $editor --build ../candidate --out ../sdk-results --glb $cap --jobs 4
python -B tests/sdk/test_schemas.py --observed ../cli ../sdk-results/profiles
python -B scripts/sdk/test.py --editor $editor --build ../candidate --out ../encounter-results --existing --jobs 4
$dist = (Resolve-Path "../Offline check 港/Windows").Path
python -B scripts/sdk/native.py proof --dist $dist --out ../lifecycle
python -B scripts/sdk/native.py examples --dist $dist --kits ../creator-a/kits --out ../example-lifecycle
python -B scripts/sdk/native.py cards --dist $dist --out ../camera
python -B scripts/sdk/native.py sample --dist $dist --out ../short-check
python -B scripts/sdk/native.py soak --dist $dist --out ../endurance
python -B scripts/sdk/report.py ../endurance
```

The test runner uses the pinned Windows editor in headless mode against both staged source and exported data. It checks diagnostic text, process results, completion markers and evidence agreement. The `example_city` case admits the committed Lantern Locks project and completes Quick, so source and pack must agree on its digest. Each run receives a separate writable profile. An external sampler queries the specific child handle so review metrics can run without a synchronous shell command in the render loop. The nonmusical suite omits the existing score, title-audio and focus tests that require the original music.

The native harness launches the release executable with its own empty, marked test profile. The proof runs the title, package installation, extraction, update, rollback, disappearance, reinstall, replay and uninstall path. The examples mode runs the same path with external creator kits and adds the tamper and `LOADED` checks. The cards mode writes stills and a 30 Hz sequence from selected segments of a 60 Hz run. Only the initial close camera hides the normal HUD. The three-second sample is diagnostic. Soak uses recorded draws at full internal target size in a small off-screen window with VSync disabled. It includes one minute of warm-up per preset and full Quick and Standard operations until at least 1,800 measured seconds have elapsed. Keep raw rows including resets and terminal saves. See the [benchmark protocol](../benchmark-protocol.md) for separate physical display, stress and human qualification requirements.

For a separate development density measurement, use `python -B scripts/sdk/measure.py ../engine/Godot_v4.7.2-stable_win64.exe ../candidate/Windows/CivicPulse.pck ../density-sample 0`. This uses the editor with the pack. Add the preset, decoration count and warm-up seconds after the duration, for example `performance 100000 60`. Use 0, 10,000 and 100,000 distributed decorations in separate runs. The extra static objects are small instances spread over 100 chunks with normal culling. The active 1,000-actor case adds 250 projectiles. Check the actual reported viewport. It does not establish a release frame-time claim.

Use the [operation guide](operations.md) to restore a previous revision. The older game can be relaunched directly. Leave the original profile, prior package bytes and both generations intact. External publication, distribution rights, signing, Workshop and physical-device approval remain with the owner.
