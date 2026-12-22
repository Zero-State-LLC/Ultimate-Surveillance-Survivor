# District streaming and lighting study

[U‑15](../.scratch/ultimate/issues/U-15.md) · A04, A14, A15, A16 · Isolated developer lab

## Planned verification

Under [delegated engineering authority](../specs/product.md), exercise the public chunk request and completion interface with real candidate 001 geometry. Check negative coordinates, replacement requests and out-of-order delivery across runs. Exercise the renderer with the same positions on source and a Windows export to compare chunk residency, actor feet, ramps, gate activation, cover registration and level of detail. Measure native stills separately. Tests do not establish interactive legibility, true gameplay cards or Gate 1. No human review is implied.

## Implementation

The [presenter](../lab/districts/city.gd) admits a complete [U‑03 recipe](u03-recipe.md) through `reset(recipe,generation)` after entering the tree. An invalid reset preserves the previous city. Call `present(snapshot, [], quality)` each rendered frame with player x, y, z in Q8, surface or link ID, unlocked gate tokens including open, and a tick. Use high or performance. The shell owns commands and movement. This lab has no combat event consumer. Do not connect it to a release scene. Its standalone runner uses fixed reference poses without HUD.

Ground, ramp decks, gates and all 23 cover shapes remain resident. The courier follows the supplied anchor. A wall on the sightline collapses visually to a marked footprint and returns to height once clear. The camera follows from (7,25,14) metres at a 43° vertical field of view. The historical standalone study switches moods at the nearest hub for comparison. The playable encounter uses the shared evening clock below and, since encounter view v2, frames the courier from 45° at the same range, bearing and lens ([Civic Pulse lighting](art/CIVIC_PULSE_LIGHTING.md)).

[Residency](../lab/districts/residency.gd) prefetches cosmetic lots within 48 m of a 128 m cell, then retires them beyond 60 m. Up to two [workers](../lab/districts/frontage.gd) prepare transform and color buffers from detached copies. Each piece belongs to one cell by its center. Matching [tickets](../lab/districts/stream.gd) require the run, complete recipe digest, cell and request serial. Only the main thread installs MultiMeshes. Buildings beyond 96 m from the hub are culled, facade detail disappears at 60 m and Performance omits the closest trim layer. A stale request can finish but cannot install after eviction, reentry or reset. The playable encounter stages its own residency and city presenter instead. Far stand-ins replace the 96 m cut, detail fades by visibility range, ramps draw in per-cell batches and frontage masses and solids occlude. The [frontage payload contract](frontage-payload.md) separates the bake from that install.

| Site | Art study |
|---|---|
| Residential Wedge | Sunlit stacked bay windows, balconies, crossing paint and amber trim |
| Transit Cut | Twin tram tracks, red and teal rolling stock and platform edges |
| Civic Plaza | Checker pavers, radial brass inlay and colonnades |
| Service Seam | Rain-dark loading strips, wet specular pools, shutters and gantries |
| Grid Junction | Night circuit lines, edge lighting and neon tower bands |
| Authority Court | Red banners, long shadows and square inlaid rings |
| Phoenix Steps | Plank variations, tram approach, dock posts, boats and wave highlights |

## Reproduction

From the project root, use the verified portable Godot 4.7.2 console editor and separate Windows release templates as in [U‑01](u01-oracle-and-shell.md). Set `$Godot` and a fresh absolute `$Out`. Retain outputs outside the project, inspect exit status and reject any Godot error or warning, including on exit zero. Use a normal isolated Windows profile. No historical pack is needed.

```powershell
$path = Join-Path $Out 'src'
New-Item -ItemType Directory -Path $path,"$Out/high","$Out/performance" -ErrorAction Stop | Out-Null
Copy-Item lab/districts/*,game/world*.gd $path
$check = (Resolve-Path tests/districts/stream_test.gd).Path
& $Godot --headless --path $path --import
& $Godot --headless --path $path --script $check
& $Godot --headless --path $path --export-release "Windows Desktop" "$Out/District.exe"
& $Godot --headless --main-pack "$Out/District.pck" --script $check
python -c "import subprocess,sys; subprocess.run(sys.argv[1:], check=True,timeout=90)" "$Out/District.exe" -- --output "$Out/high"
python -c "import subprocess,sys; subprocess.run(sys.argv[1:], check=True,timeout=90)" "$Out/District.exe" -- --output "$Out/performance" --performance
python -B tests/districts/check.py "$Out/high" "$Out/performance"
```

## Observations on 2026-12-12

Base `fe2be3d297aad6720c56eada877b8152bacff11f`. See the [receipt](evidence/u15/receipt.json) for exact source, executable, release pack and PNG digests. Tests progressed from failing [token](evidence/u15/red01.txt), [registration](evidence/u15/red02.txt), [residency](evidence/u15/red03.txt) and [lighting](evidence/u15/red04.txt) checks to matching [source](evidence/u15/source.txt) and [release pack](evidence/u15/pack.txt) reports. The [checker](../tests/districts/check.py) confirmed distinct PNGs of the expected dimensions, fixed poses and gate conditions, sample continuity and lower trim density across all seven pairs. Keep the full-resolution PNGs with the local capture set.

Windows x64, RTX 5060 Ti, Forward+ Vulkan 1.4.357, Standard seed 20261212, scale 1, uncapped, VSync off, 160×90 non-focusing preview around a full internal viewport. Each site settled before 24 discarded warmup draws and 48 measured post-draw intervals, giving 336 samples per preset. No thermal or background-load control. Readbacks followed timing. GPU counters can lag. Nearest rank values below.

| Profile | Wall p50 / p95 / p99 / max, ms | GPU p95, ms | Peak renderer video bytes | Raw data |
|---|---|---|---|---|
| High 2560×1440, 2× MSAA, SSAO | 2.361 / 4.695 / 4.815 / 4.939 | 4.650 | 369,076,720 | [Poses](evidence/u15/high/study.json) · [frames](evidence/u15/high/frames.csv) |
| Performance 1920×1080 | 1.548 / 2.265 / 3.528 / 5.493 | 1.148 | 136,505,840 | [Poses](evidence/u15/performance/study.json) · [frames](evidence/u15/performance/frames.csv) |

The release static memory counter returned zero, leaving process RAM unmeasured. These settled poses omit streaming transitions, gameplay events, encounter density and audio. Human review, full gameplay cards, camera motion, sustained performance, hardware resource drift and Gate 1 are open. Keep U‑15 isolated.

## Provenance

Original project-authored GDScript geometry, material shaders, color tables, architecture and actor under `lab/districts`. Recipe input uses the unchanged 001 compiler. No external textures, mesh libraries, music, maps, previous game packs or native extensions. Rebuild with the commands above. The [receipt](evidence/u15/receipt.json) identifies each source by path and SHA-256. Internal engineering use of the unsigned binary only. No commercial license or redistribution grant is inferred. See [asset policy](asset-policy.md) and [acceptance](../specs/acceptance.md).

## Review regression pass

The [first regression](evidence/u15/red05.txt) exposed changing limb transforms when the renderer repeated a tick, a missing ramp contact and floating harbor geometry. The [second](evidence/u15/red06.txt) also caught worker starvation after removing the presenter from the tree. The [updated fixture](../tests/districts/stream_test.gd) inspects the soles and halo on the actual 1:8 link, distinguishes a repeated pose from an idle next tick and checks the water intersection of the hulls and pilings. It observes visible batches on each side of the 60 m and 96 m distance thresholds, then verifies removal and reattachment while jobs are outstanding.

A committed pose now anchors the feet to the incline. Repeated samples preserve the previous transforms. The harbor uses one world water height and the stream manager cancels only the matching request when joining a discarded job. The paired samples above come from the revised build.

## Seven playable windows

The opt-in [encounter study](residential-trace.md) now drives [one accepted command tape](../lab/encounter/journey.gd) through all seven districts with Chorus on Assist, seed 20261212. It uses the player camera throughout. Stops 1600–1606 visit Residential, Transit, Service, Civic, Grid, Court and Phoenix in that order. A second accepted branch turns west at tick 1199. Inspect 1640 and 1680 and the tram sequence for the crossing arms and shuttle. Original generated geometry in transit.gd uses no external assets. The build receipt records source hashes.

Independent review found the through-route missed the car and sparse capture lost active warnings. Replay now consumes all intermediate feedback. The [native check](../tests/art/native_windows.py) requires the same damage and ring captions at 7739 and line warning at 9357 as uninterrupted play.

Each window covers four warm-up draws, twelve post-draw intervals and eight subsequent motion images. Readback begins after timing. The districts.json receipt includes the active stream jobs, RSS and frame counters. Intervals include CPU work and sampling. Loading can continue during sampling. Sparse presentation between windows omits traversal costs. These software Vulkan diagnostics cannot establish A15, full scene-card coverage or human Gate 1. Keep this study isolated from the title.

## Continuous crossing diagnostic

From a verified [encounter build](residential-trace.md), run the following commands in a graphical Linux session with two fresh output locations. Use the matching Windows executable for Windows measurements.

```sh
../trace-build/Linux/CivicPulse.x86_64 -- --crossings "$PWD/../performance-crossings"
../trace-build/Linux/CivicPulse.x86_64 -- --crossings "$PWD/../high-crossings" --high
```

This is a 1080p diagnostic for either preset. Each process starts the same live route, warms 60 draws, then records 1,800 consecutive post-draw intervals through Transit Cut, Service Seam and Civic Plaza. It crosses X=0 at tick 2053 and Z=0 at 2919. See crossings.json for camera poses, active jobs, residency, cutaways, player coordinates and renderer counters. Playback covers 30 simulation seconds. Its wall duration depends on rendering speed. The meter includes sampling work. There are no capture readbacks during the timed window. Keep the output private with the build receipt and machine settings.

[Continuity checks](../tests/art/crossings.gd) require identical inputs, poses, cutaways, cell transitions and authority hashes across presets. Headless process frames verify continuity only. Neither this route nor the seven windows establish peak combat load, reference-GPU budgets or sustained stability.

Service Seam adds an original tick-driven rain study in a single mesh. Reduced motion hides the drizzle and ripples. The [rain checks](../tests/art/rain.gd) cover committed time and district boundaries. Inspect the wet street and crossing in motion for contrast and distracting repetition.

[Hosted 2a56a0b](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/actions/runs/49040920429) passed both desktop exports, Linux standalone, seven 1080p High windows, 56 district frames and 21 shuttle frames. The [window summaries and final frame counters](../tests/art/windows-2a56a0b.json) show median intervals of 480–565 ms on llvmpipe and final sample RSS of 1.356–1.357 GB. Grid Junction was the slowest of these brief windows. These software-rendered intervals are far outside the game budget. They measure the hosted CPU rendering path. They cannot predict Windows GPU performance or long-term memory growth.

## Cover, retirement and the north pier

Run the [encounter build](residential-trace.md) with the [card procedure](review-packet.md).
The [detour](../lab/encounter/detour.gd) moves behind the east mount. Cover opens on tick
551 (558 before encounter view v2) and returns on 591. Compare the three stops at 550, 574 and 594 across Performance
and High, then inspect the two motion strips for sightline interruptions. The
[detour test](../tests/art/detour.gd) checks all 45 samples per preset and compares the
authoritative digest. The north pier stops at 11900, 11928 and 12356 belong to a separate
run that leaves the hold. They do not show the winning route.

The [retirement replay](../tests/art/eviction.gd) samples 21 points on the Phoenix
sidestep route. It checks six cell changes, prefetch within 48 metres and release beyond
60 metres, including reloading the same frontage. The player cell must already be
present on entry. Camera identities, player pose and final digest must match the run
without the district presenter. Sparse sampling cannot measure stalls.

The [interruption test](../tests/art/interrupt.gd) closes the crossing capture at tick
1140 during warmup. The verifier requires the specific probe marker and exit 20 on source
and both packs. A successful capture still requires exit zero and the full receipt.


## Dusk through night

The [encounter lighting](../lab/encounter/evening.gd) follows committed play time
across all seven districts. A low apricot sun fades through rose and violet. Street
lighting and window emissions rise during twilight. Cool moonlight stays in place
from tick 7200, two minutes at 60 Hz, through extraction. Short practice traces
may finish before nightfall. Retries restore dusk. Pause and upgrade choices hold
the light with the simulation. Reduced motion fixes the shadow angle while colors change. The clock has no effect on sensing, movement or AI.
Each district grades the clock with its own key, fill, fog, lamp colour and haze,
blended continuously by distance to each hub ([Civic Pulse lighting](art/CIVIC_PULSE_LIGHTING.md)).

The frozen study presenter reuses one directional shadow map and five local
lights. Four pools frame each intersection and a fifth illuminates the nearest
crossing. Local lights fade before reassignment. The playable encounter keeps
that shadowed key and the five reused pools, and adds an unshadowed rim
directional and an unshadowed cyan glow under the lens of each of the 14
non-relay watchtower cameras ([Civic Pulse lighting](art/CIVIC_PULSE_LIGHTING.md)). The HUD and field geometry keep their
original colors. The [clock test](../tests/art/evening.gd) checks replay seeks,
both presets, the full district circuit, restart and unchanged state. The
[street test](../tests/art/lamplight.gd) checks light reuse on a hub crossing.

For native comparison run the [card procedure](review-packet.md). On the
accepted Contracts route compare 1600 at tick 55 with stops 3600, 5400 and 7200,
then 12031 during extraction. Check the field outlines, amber jacket, attack
line, unlit corners, lamp handoffs and wet ground. Use the matching gameplay
build for independent review. Keep the earlier daylight captures as a baseline.
