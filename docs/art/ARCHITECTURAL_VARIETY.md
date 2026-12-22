# Architectural variety and presentation-only verticality

Encounter-side procedural frontage override (`lab/encounter/frontage.gd`, staged via `scripts/verify_encounter.py`), keeping frozen `lab/districts/frontage.gd` untouched for `CivicRelay` parity.

## Design rules

- **Presentation-only verticality:** All geometry sits strictly outside the `24.0 m` playable pad curb (`z - d/2 >= 24.0 m` in pad-wall space), keeps the central ramp gap (`slot == 0`, `|along| < 2.45 m`) clear, and creates zero collision shapes or gameplay state changes.
- **Civic Seam palette (zero legacy neon):** Uses muted district accents aligned with `lab/encounter/atmosphere.gd` and warm `LAMP`/`AMBER` window emissions; removes all 147 legacy cyan (`#32faff`, `#28cdda`), neon-red (`#ff543e`), and magenta (`#ff487e`) boxes previously generated on Grid Junction, Authority Court, and Phoenix Steps.
- **Frontage payload contract (`docs/frontage-payload.md` v1):** Worker-side only (`bake(token, pads)` returns packed 16-float rows, never scene objects), deterministic across runs, keeps every box corner within `<= 45.0 m` of its per-`(cell, pad)` piece origin (observed max `40.62 m`), emits upright positive-scale level-0 occluder masses (`>= 2 m` per axis) and far stand-in landmarks (`>= 6 m` major axis, with slim vertical landmarks `< 2 m` wide so they contribute to far skyline silhouettes without generating bogus occluders), respects folded hero-facade lots on Residential Wedge (`pad 0` north slots `±2`) and Service Seam (`pad 3` north slots `±1`) with zero neighbor overlap, guards negative custom-city elevations on harbor pilings, and indexes styles via `posmod(index, 7)` for arbitrary custom city sizes (`0, 1, 3, 9+`).

## Seven district families (OBSERVED via `tests/city/arch_variety.gd`)

| Pad | District | Architectural family | Rows `[L0, L1, L2]` | Far / Occ | Max height | Building spread | Max corner radius |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: |
| 0 | Residential Wedge | SF bay-window rowhouses, stepped brick walkups with cedar water tanks, setback penthouses | `[144, 889, 793]` | `120 / 22` | `20.47 m` | `9.56 m` (8 steps) | `35.55 m` |
| 1 | Transit Cut | Trackside concrete viaduct arches, parked Civic Seam trams, `13.30 m` dispatch signal towers; cross-street buttressed retaining walls & `13.53 m` vent shafts | `[116, 160, 108]` | `84 / 32` | `13.53 m` | `7.53 m` (6 steps) | `40.62 m` |
| 2 | Civic Plaza | Beaux-Arts limestone colonnades, stepped pediments, `19.40 m` corner clock-bell rotundas | `[172, 220, 152]` | `148 / 28` | `19.40 m` | `9.94 m` (3 steps) | `22.11 m` |
| 3 | Service Seam | Sawtooth clerestory machine halls, twin `14.2 m` industrial silos, `16.47 m` brick smokestacks | `[168, 434, 268]` | `96 / 38` | `16.47 m` | `9.27 m` (9 steps) | `34.81 m` |
| 4 | Grid Junction | Oppressive dark charcoal/slate brutalist server-exchange monoliths (to `22.55 m`) & low armored relay bunkers with slim microwave masts (zero neon) | `[104, 280, 128]` | `64 / 40` | `22.55 m` | `8.75 m` (5 steps) | `35.93 m` |
| 5 | Authority Court | Monumental plum-granite judicial monoliths, deep oxblood tribunal banners, cantilevered balconies & `21.74 m` twin watch-obelisks (zero neon) | `[180, 224, 88]` | `152 / 32` | `21.74 m` | `10.04 m` (4 steps) | `22.70 m` |
| 6 | Phoenix Steps | Harbor-side timber quay, moored ferries, `15.04 m` dockside gantry cargo cranes (grounded on extended apron + full-height level-0 spine); landward cedar/slate coastal terraces & `15.30 m` harbor signal lantern house | `[116, 300, 156]` | `76 / 12` | `15.30 m` | `13.54 m` (7 steps) | `34.96 m` |

## Verification (OBSERVED)

- **Red-first check:** `tests/city/arch_variety.gd` failed against frozen `lab/districts/frontage.gd` (147 legacy neon boxes on pads 4–6, identical `[184, 152, 136]` structure on pads 2 & 5, flat `6.0 m` Transit Cut, `9.23 m` Service Seam).
- **Green regression suite (0 Godot warnings/errors):** `arch-variety`, `sight`, `perimeter`, `plaza`, `transit`, `detour`, `eviction`, `evening`, `lamplight`, `rain`, `crossings`, `quay`, `benchmark-cards`, `density-infra`, `street`, `view`.
- **Live 1080p visual inspection:** 8-frame Civic Seam playthrough (`terminal=extracted`, tick `9832`) verified protruding bay-window frames/panes, folded-lot alignment, Transit Cut signal towers & parked trams, Grid Junction zero-neon monoliths, Authority Court plum-granite/oxblood facades, and Phoenix Steps quay clearance under the 45° gameplay camera.
