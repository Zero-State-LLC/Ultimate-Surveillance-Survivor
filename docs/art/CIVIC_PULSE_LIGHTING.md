# Civic Pulse lighting and camera

Encounter grade v2.1 and encounter view v2 for the playable Civic Pulse build
(`lab/encounter`). Presentation only: the kernel, tapes, receipts, rules, arena,
worldgen and the frozen CivicRelay study (`lab/districts`, `lab/relay`) are
untouched. The [lighting bible](LIGHTING_BIBLE.md) still governs the corridor lab.

Implemented in [atmosphere.gd](../../lab/encounter/atmosphere.gd) (district table,
rig, span-wire luminaires, surface values), [evening.gd](../../lab/encounter/evening.gd)
(clock times district grade), [main.gd](../../lab/encounter/main.gd) `VIEW`,
`_frame` and `cut_sightline` (camera and cutaways), [rain.gd](../../lab/encounter/rain.gd)
(streak projection from the real eye) and [watchworks.gd](../../lab/encounter/watchworks.gd)
(sensor lens glow). Measurements: [framing_study.gd](../../tests/art/framing_study.gd),
[gpu_cost.gd](../../tests/art/gpu_cost.gd) and the raw outputs in
[evidence](evidence/) (`civic-pulse-*.json`).

## Why

The encounter read as flat pastel mid-grey from almost straight above, with a
courier about 50 px tall at 1080p. The original Surveillance Survivor identity is
a dark, watched city: visible surveillance hardware, local light under fixtures,
fog closing the distance and wet streets. Darkness here must come from where
light falls, not from exposure.

## Global levels

Grade v2 (commit 2bcce06) darkened the frame mainly through global levels: a
different tonemap, a lower key and a lower fill. An independent review flagged
that, and the isolated measurements below confirm it. Grade v2.1 puts the global
levels back to the Civic Seam baseline (5a25efb) except for one stated change.

| Level | Baseline 5a25efb | Grade v2 (2bcce06) | Grade v2.1 |
| --- | --- | --- | --- |
| Tonemap | Filmic, exposure 1.04, white 4.5 | ACES, exposure 1.0, white 6.0 | Filmic, exposure 1.04, white 4.5 |
| Key energy, dusk to night | 1.015 to 0.46 | (1.0 to 0.32) × district gain 0.46 to 0.95 | (1.015 to 0.46) × district gain 0.75 to 1.3 |
| Key colour | Clock sun | Clock sun × district tint (luminance 0.65 to 0.89) | Clock sun × district tint at unit luminance |
| Mean effective key across districts | 1.0 | 0.555 | 1.0 |
| Fill energy, dusk to night | 0.88 to 0.67 | (0.6 to 0.33) × district gain 0.86 to 1.75 | (0.88 to 0.43) × district gain 0.8 to 1.2 |
| Fill colour | Clock fill | Clock fill × district tint (luminance 0.66 to 0.84) | Clock fill × district tint at unit luminance |
| Mean effective fill across districts | 1.0 | 0.962 of a lower base | 1.0 at dusk |

Each v2.1 gain column averages exactly 1.0, so district grading moves light
between districts and never lowers it overall. The one global level change is
the night end of the fill: 0.43 against the baseline's 0.67. The reason is that
pools only read against a darker surround. The pools were raised from 3.2 to 8.0
and tightened (below). On the three night cards the play area holds its
baseline brightness (0.227 to 0.257 against 0.221 to 0.258 in the play box).

ACES at 1.0 / 6.0 is not an exposure cut at mid grey. It maps 18 % grey about
10 % brighter than Filmic 1.04 / 4.5, but deep shadow about 57 % darker at a
0.02 input (INFERRED from the two tonemap curves). The tonemap-only cards agree:
dusk cards fall 0.5 to 4.4 % and night cards 22 to 24 %. That toe is why v2
needed albedo floors to stop night roofs reading as holes, and it is why v2.1
returns to Filmic.

## Where the darkness comes from

Isolated High benchmark cards on the RTX 5060 Ti, mean of the eight cards. Every
run used a fresh, empty profile, so captions, bindings and quality match the
defaults. Luma is Rec. 709 on the sRGB values. "Band" is the frame between the
HUD rows. "Play" is a 440 × 220 px box around the courier and "surround" is the
rest of the band. Global-only means the baseline with only that version's
global levels applied (tonemap, key and fill energy and gains). Local-only means
that version with the baseline's global levels restored. The raw numbers and
crop definitions are in
[civic-pulse-luma.json](evidence/civic-pulse-luma.json) (OBSERVED).

| Version | Band | Play | Surround | Darkening (band) |
| --- | --- | --- | --- | --- |
| Baseline 5a25efb | 0.308 | 0.325 | 0.305 | |
| v2, global levels only | 0.235 | 0.245 | 0.234 | 0.073, of which the tonemap alone is 0.023 |
| v2, local changes only | 0.301 | 0.321 | 0.299 | 0.007 |
| v2 (2bcce06) | 0.233 | 0.251 | 0.231 | 0.075 |
| v2.1, global levels only | 0.295 | 0.312 | 0.292 | 0.013 (45 %) |
| v2.1, local changes only | 0.292 | 0.306 | 0.290 | 0.016 (55 %) |
| v2.1 | 0.279 | 0.294 | 0.277 | 0.029 |

In v2 the global levels alone produced all of the darkening, and play and
surround fell by the same 23 to 24 %. In v2.1 the frame is 9 % darker than the
baseline and a little over half of that (55 %) comes from local means: depth
fog, darker upper storeys and roofs, tighter pools and the near-level rim.
Play and surround fall by about the same share overall (9.5 % and 9.2 %). The
difference is in where it lands. The dusk loss is concentrated in Phoenix,
Transit and the crossing, where the fog closes in. On the night cards the play
box holds the baseline while the surround falls in Service, so pool contrast
(play over surround) rises from 1.39 to 1.49 there and from 1.44 to 1.49 in
Grid, and stays at 1.18 to 1.19 in Court.

v2.1 is lighter than v2. Lane A's files cannot darken the frozen pavement,
which fills most of the frame, without lowering global light again. Going
darker is a choice for the owner: either a deeper global level or a change to
the frozen district pavement.

## Hierarchy

| Layer | v2.1 setting | Job |
| --- | --- | --- |
| Clock | `evening.gd`, unchanged timing: dusk, twilight from tick 2880, night from 7200 | Time of day, shared by every district and by retries |
| District grade | `DISTRICTS` in `atmosphere.gd`, blended by distance to each hub (softmax, 6 m width); on a pad its own district holds all but about 0.005 % of the weight | Key and fill tint and gain, depth fog colour and start, lamp colour, window glow, rim, mist |
| Key | Clock sun × district tint, baseline energy × district gain; one shadow map | Form and one shadow direction |
| Fill | Clock fill × district tint, baseline dusk energy × district gain | Soft shadow floor |
| Rim | Unshadowed directional from beyond the subject, 6° above the street, toward the eye | Separates actors and roof edges; at 6° it grazes the street with about a tenth of its energy |
| Depth fog | Depth mode, starts 27 to 38 m from the eye (the eye is 29.5 m from the courier), closes 34 m later, curve 1.35 | The far streets fall into a murk darker than the dusk sky; the play radius stays clear. At night the murk keeps a slight haze floor so distance does not go black |
| Practicals | Span-wire pendants with glowing globes over every intersection; four corner pools (8.0 × district lamp gain, 9 m range, attenuation 1.6) under them and a warm pylon light (7.2, 11.5 m) | Visible sources and tight pools: the pad is lit, the streets beyond fall dark |
| Sensor glow | One unshadowed cyan glow under each of the 14 non-relay watchtower lenses | Visible surveillance hardware |
| Volumetric haze | High preset only, density 0.004 × haze × mist | Halos around lamps. Thickest in Transit and Phoenix |
| Wet specular | SSR on High; puddle roughness 0.16 on Residential asphalt; roofs roughness 0.42 | Lamp reflections on wet paving and roofs |
| Surface values | Upper storeys fall to half value; roofs and kit tops sit 45 % below the street; slate floors of 0.045 to 0.075 albedo | Value grouping: street level holds the light, the city above recedes, massing never reads as holes |

## Districts

| District | Mood | Key gain | Fill gain | Lamp | Fog | Mist |
| --- | --- | --- | --- | --- | --- | --- |
| Residential Wedge | Golden-slate dusk, warm sconces | 1.0 | 1.0 | `ffb866` | `3d3a3c` from 36 m | 1.0 |
| Transit Cut | Fog-veiled coastal overcast, mercury lamps | 0.75 | 1.15 | `d2e0e2` | `56646c` from 32 m | 2.2 |
| Civic Plaza | Raking civic key, brass lanterns | 1.25 | 0.8 | `ffc47e` | `30343a` from 38 m | 1.0 |
| Service Seam | Blue-slate rain under sodium | 0.8 | 1.0 | `ff9d45` | `1f2a34` from 32 m | 1.6 |
| Grid Junction | Foggy civic night, cold white pendants | 0.9 | 1.0 | `e2eaee` | `1b2630` from 32 m | 1.4 |
| Authority Court | Plum fog, amber court lamps | 1.3 | 0.85 | `ffb057` | `2f2632` from 34 m | 1.0 |
| Phoenix Steps | Misty blue-hour harbour, phoenix-gold bollards | 1.0 | 1.2 | `f2b65c` | `4c6170` from 27 m | 2.6 |

Grid and Court keep the pendant centre clear of a sensor pod because their boss
rings sit there. Grades are identical on both presets; quality toggles only SSAO,
SSR and volumetric haze. The span wires and pendants are cleared from the
courier sightline by the same discard as the overhead cables.
[evening.gd](../../tests/art/evening.gd) requires every pair of districts in the
table to differ by at least 0.08 in some channel or relative value, and every
pad to present its own row. It goes red when one district copies another or all
seven match. It also checks the full grade, lamps included, for preset
independence, and keeps in-play night lamps at or below 12.0 (8.0 × the
brightest district lamp gain, 1.5).

## Camera

Encounter view v2 keeps the frozen presenter's 29.5 m range, bearing (1,0,2) and
43° vertical field of view and lowers the elevation from 58° to 45°:
`VIEW = (9.328125, 20.859375, 18.65625)`, exact 1/64 m steps so recorded poses
compare bit for bit. `_frame` in `main.gd` places the eye after the frozen
`city.present` and recomputes cutaways for the new sightline with
`cut_sightline`. That function uses the presenter's rule: any cover solid grown
by 0.21 m that crosses the courier-to-eye segment flattens to 3.8 % height.
`lab/districts` is frozen, so the rule cannot move onto the presenter.
[detour.gd](../../tests/art/detour.gd) instead requires `cut_sightline` to
reproduce the presenter's own cut and kerb heights on the presenter's own eye
along the Residential detour. A changed kerb height turns it red. The title view
and the frozen CivicRelay study keep their own cameras. Every overlay layout
test that judges the shipped view takes its camera from `VIEW`.

[framing_study.gd](../../tests/art/framing_study.gd) measures the accepted
Contracts journey (Chorus, Assist, seed 20261212) at 1080p with an isolated
profile. The table averages the standard-HUD captures at ticks 550, 935, 3015,
3600 and 5460. Raw output, with the enlarged-HUD capture at 7740 and identical
kernel digests at every angle, is in
[civic-pulse-framing.json](evidence/civic-pulse-framing.json) (OBSERVED):

| Elevation | Courier height | Ground ahead in safe band | Ground behind | Width at courier depth | Occluders on sightline |
| --- | --- | --- | --- | --- | --- |
| 58° (frozen) | 49.6 px | 9.4 m | 7.0 m | 41.3 m | 0 |
| 45° (v2) | 65.4 px | 12.6 m | 7.8 m | 41.3 m | 0 |
| 40° | 70.6 px | 14.7 m | 8.3 m | 41.3 m | 0 |

All 15 attack forecasts on the route enter the safe band with the same warning
lead at every angle (minimum 24 ticks, median 48); none stays off-screen. Width
at the courier's depth does not change because range, bearing and lens do not,
so the edge cues see the same lateral world. 45° rather than 40° keeps more of
the forward view without letting tall frontage fill the top of the frame.
The Residential detour cover now opens at tick 551 instead of 558 and still
closes at 591.

The courier is 65 px tall at 45° against 49.6 px at 58°. At that size, a
Vendor leader that grazed the courier's no-cross box made the combat tag jump
columns. Standard tags now slide a few pixels away from the courier before they
relocate ([overlay.gd](../../lab/encounter/overlay.gd) `_clear_plate`). The
courier boxes in [tags.gd](../../tests/art/tags.gd) and
[labels.gd](../../tests/art/labels.gd) are sized for the 65 px courier.

## Exposure bands (PROPOSED for the encounter)

The corridor bands assume an overcast day. The encounter runs dusk to night, so
v2.1 proposes two bands, measured on the isolated High benchmark cards inside
the HUD-free world centre of the frame:

| Band | Mean luma | Pixels under 0.02 | Pixels over 0.8 |
| --- | --- | --- | --- |
| Dusk districts (Residential, Transit, Plaza, Phoenix, crossings) | 0.27 to 0.42 | under 2 % | under 3 % |
| Night districts (Service, Grid, Court) | 0.17 to 0.27 | under 1 % | under 3 % |

World-centre means, isolated High cards (OBSERVED, civic-pulse-luma.json):

| Card | Baseline | v2 (2bcce06) | v2.1 |
| --- | --- | --- | --- |
| Residential approach | 0.417 | 0.318 | 0.391 |
| Transit overview | 0.426 | 0.291 | 0.382 |
| Civic Plaza combat | 0.367 | 0.345 | 0.341 |
| Service Seam rain (night) | 0.220 | 0.146 (2.7 % under 0.02) | 0.206 |
| Grid Junction phase 3 (night) | 0.197 | 0.184 (3.0 % under 0.02) | 0.198 |
| Court phase 1 charge (night) | 0.203 | 0.193 | 0.215 |
| Phoenix approach | 0.396 | 0.276 | 0.289 |
| Crossing start | 0.403 | 0.291 | 0.365 |
| Mean | 0.329 | 0.256 | 0.298 |

Baseline night cards sat at 0.197 to 0.220 with no crushed pixels. v2 reached
0.146 with 2.7 to 3.0 % of pixels under 0.02. v2.1 keeps the night cards at
0.198 to 0.215 with at most 0.01 % of pixels under 0.02 and at most 0.52 % over
0.8. Its contrast comes from tight pools, lit glass and signals against darker
roofs and upper storeys. Every v2.1 card at both presets, on both GPUs, falls
inside the proposed bands. Frames are identical on the two GPUs at the same
preset. Performance renders slightly lighter than High (world-centre mean
0.314 against 0.298, Transit 0.417 against 0.382) because it has no volumetric
haze or SSAO; the grade itself is identical, as the clock test requires.

## Frame cost

The card08 timing in the benchmark cards is wall clock with vsync on, so it
measures the display cadence (it clusters near 6.1 and 8.0 ms) rather than
rendering cost. Its numbers are indicative only. [gpu_cost.gd](../../tests/art/gpu_cost.gd)
holds the encounter view on all seven hubs at dusk and at night and reads
Godot's measured GPU time at 1280 × 720 (14 holds of 120 measured frames after
30 warm-up frames). Baseline and v2.1 runs alternated, each with a fresh
profile. Raw output is in [civic-pulse-gpu.json](evidence/civic-pulse-gpu.json) (OBSERVED):

| Run | Baseline median ms (each run) | v2.1 median ms (each run) | Worst p95 ms, baseline / v2.1 |
| --- | --- | --- | --- |
| RTX 5060 Ti, High | 0.64 / 0.63 / 0.63 | 0.88 / 0.88 / 0.87 | 0.70 / 0.98 |
| RTX 5060 Ti, Performance | 0.53 / 0.52 / 0.51 | 0.58 / 0.58 / 0.56 | 0.59 / 0.64 |
| Radeon 8060S, High | 1.99 | 2.93 | 2.26 / 3.10 |
| Radeon 8060S, Performance | 1.53 | 1.68 | 1.77 / 1.92 |

The machine was not quiet: 14 to 18 Godot processes from other work were open
throughout, though GPU utilisation read 1 to 8 % before each run. Repeats on the
RTX agree within 0.02 ms and the order alternated, so the differences are
consistent, but treat the absolute values as indicative. v2.1 costs about
0.24 ms more GPU time on the RTX at High (38 %) and 0.05 ms at Performance
(9 %). On the integrated Radeon it costs 0.94 ms more at High (47 %) and 0.15 ms
at Performance (10 %). The High increase comes with SSR and volumetric haze,
which are new at High; Performance turns both off. Every figure is far inside a
16.7 ms frame. Wall-clock card08 medians for v2.1 were 6.2 to 6.9 ms against
6.1 to 8.0 ms for the baseline (vsync on, indicative only), with draw calls
420 to 435 at High and 356 to 373 at Performance.

## Isolation

The first v2 after-set loaded a shared player profile that an earlier unisolated
run had rewritten (dodge on Z, captions off, enlarged HUD, Performance). Those
frames showed "Z / RMB" and no captions. Every figure in this document comes from
runs with a fresh, empty profile per run, like `verify_build.isolated_environment`.

## Open

- No human playtest of v2.1. Readability numbers are geometric and per frame.
- The HUD still covers about a third of the frame at standard size (`overlay.gd`).
- The Court pad tilt in `moderate_view.gd` assumes the unchanged bearing, which v2 keeps.
- Projection unit tests (`test_view.gd`, `projection_scale.gd`) and studies of the frozen presenter still use the 58° pose. They test projection and the frozen study, not the shipped view.
- Low spec was measured on an integrated Radeon 8060S, not a minimum-spec machine.
- Going darker than v2.1 needs an owner choice: either a deeper global level or a change to the frozen district pavement.
