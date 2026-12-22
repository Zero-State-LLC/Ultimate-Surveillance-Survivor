# Frontage chunk payload contract (encounter, v1)

Traces to U-15 ([districts](u15-districts.md)), acceptance A04 and A15, lane city-render.
This contract separates the frontage bake from install and visibility. A later
architectural-variety change can replace the bake and its rows without touching
[`lab/encounter/residency.gd`](../lab/encounter/residency.gd). The install side
reads a bake only through this page. The `_contract` section of
[`tests/city/scalability.gd`](../tests/city/scalability.gd) pins it with a
synthetic payload.

The frozen CivicRelay study keeps [`lab/districts/residency.gd`](../lab/districts/residency.gd)
and its hard 96 m building cut. `scripts/verify_encounter.py` stages the encounter
copies of `residency.gd` and `city.gd` in their place, as it does for the
atmosphere override. The bake, [`lab/districts/frontage.gd`](../lab/districts/frontage.gd),
is shared and unchanged.

## Who owns what

| Side | Code | Owns |
|---|---|---|
| Bake (worker thread) | `Kit.bake(token, pads)` in `frontage.gd` | Which boxes exist, their transforms, colours and levels |
| Split (worker thread) | `split(payload, pads, resident)` in the encounter `residency.gd` | Detail, stand-in and occluder sets, derived only from the rules below |
| Install and visibility (main thread) | `_install`, `_install_far`, `update`, `sightline` in the encounter `residency.gd` | Nodes, visibility ranges, level rule, occluder toggling |

Streaming is unchanged from the frozen residency: 128 m cells, 48 m prefetch,
60 m release, two workers, detached tokens from [`stream.gd`](../lab/districts/stream.gd)
and installation on the main thread only.

## Payload

```
{
  "token": { "key": Vector2i, "run": int, "digest": String, "serial": int },
  "rows":  { Vector2i(pad, level): PackedFloat32Array, ... }
}
```

- `token` is the detached ticket from `stream.gd`. The bake must return it unchanged
  because `Stream.accept` compares it whole. A stale token can finish but never installs.
- `pad` is an index into `admitted.recipe.surfaces` (the seven district hubs).
- `level` is the level of detail:
  - `0` means massing and primary facade, drawn at every distance the camera sees.
  - `1` means facade detail, drawn while the courier is within 60 m of that pad's hub.
  - `2` means fine trim, drawn within 60 m on the High preset only.
  Levels above 2 count as 2. A missing key means no rows.
- Each row is one box, 16 `float`s, in the `MultiMesh.TRANSFORM_3D` buffer layout:
  - Floats 0 to 11 are `[X.x, Y.x, Z.x, O.x, X.y, Y.y, Z.y, O.y, X.z, Y.z, Z.z, O.z]`.
    `X`, `Y` and `Z` are the basis columns, the scaled axes of a unit cube centred on
    its origin. `O` is the box centre in world metres.
  - Floats 12 to 15 are the colour in linear RGBA. Convert authored sRGB with
    `srgb_to_linear()`. Alpha is 1.
- A row belongs to the cell whose 128 m square contains its centre,
  `floor(O.x / 128), floor(O.z / 128)`. The bake drops the rows of other cells,
  otherwise neighbouring cells draw them twice.
- The bake is deterministic for the same cell and pads. It runs on a worker with
  detached copies, so it returns plain arrays and never scene objects or shared state.
- All rows are drawn with one unit `BoxMesh` and the encounter frontage shader
  (`FRONTAGE` in [`atmosphere.gd`](../lab/encounter/atmosphere.gd)). The shader
  reads each instance origin to fold away the lots that `street_detail.gd` rebuilds,
  and opens a 3.4 m hole on the courier's sightline. Origins must stay box centres.

## What the split derives

The constants live in the encounter `residency.gd`.

| Output | Rule |
|---|---|
| Piece origin | Per pad, the midpoint of the bounding box of all its row centres. Every node of the pad sits there, so fades measure from one point. |
| Detail | Per pad, one MultiMesh of every row, levels in order 0, 1, 2, bake order kept within a level. The level rule sets `visible_instance_count`. It fades out at `FADE_END`, 160 m from the camera to the piece origin, with an 8 m `FADE_MARGIN`. |
| Stand-in | Per pad, the level-0 rows whose longest side is at least `FAR`, 6 m. It casts no shadow. It draws at any distance while the cell has no detail and fades in from `FADE_END` once detail is installed. Every cell of the recipe gets its stand-ins as workers come free. |
| Occluder | A stand-in row (level 0, longest side at least `FAR`, 6 m) becomes a `BoxOccluder3D` when every side is at least `MASS`, 2 m, its sides follow the world axes, and its centre is not on a folded lot. The folded lots are the residential lots of pad 0 and the service lots of pad 3. A recipe without one of those pads has no such lot to fold. The occluder is the box shrunk by `INSET`, 0.15 m. Each frame before drawing, occluders within `SIGHTLINE`, 7.4 m, of the courier's feet-to-eye segment or of the shader's hole axis are switched off. |

The [encounter city presenter](../lab/encounter/city.gd) adds two things that do not
come from this payload. Ramps draw as one MultiMesh per cell, with the frozen boxes,
transforms and colours. Each drawn solid carries a box occluder 0.05 m inside each
face, so 0.1 m smaller than the solid on every axis. It is active only while the
solid itself is drawn.

## Rules for a new bake

- To keep a box visible from far away, put it at level 0 with a longest side of at least 6 m.
  Other rows exist only in the detail, which fades out from 152 m.
- A box occludes only if it is at level 0, at least 6 m on its longest side (`FAR`),
  at least 2 m on every side (`MASS`), upright and axis-aligned, and fully opaque.
  Never author a level-0 box of that size that the player should see through, such
  as a glass shell or an open frame. Make it thinner than 2 m, keep every side under
  6 m, or move it to level 1.
- Turned boxes are allowed. They draw and can be stand-ins, but never occlude.
- Keep every row, box corners included, within 45 m of its piece origin. The current
  bake reaches 40.5 m (OBSERVED, all cells and pads). The encounter camera has a
  43 degree lens, 45 degree pitch and sits 20.9 m above the courier. Pads lie within
  4 m of each other in height. From that geometry, visible ground is at most about
  62 m from the camera at 16:9 and about 102 m at 32:9 (INFERRED). A row 45 m from
  its origin therefore stays clear of the fade, which starts at 152 m. A bake that
  needs a wider spread raises `FADE_END` with it.
- Do not rely on node names, node counts or the order of pads in the dictionary.
- Keep the `update` report fields as they are: `chunks`, `active_jobs`, `detail`,
  `standins` and `idle`. [`tests/art/eviction.gd`](../tests/art/eviction.gd) pins
  the chunk sets per stop.

## Evidence

- [`tests/city/scalability.gd`](../tests/city/scalability.gd) runs headless in the verifier
  as `city-scale`. It checks the frozen ramp boxes, stand-in and detail sets per pad and
  cell, the level rule, occluders and the sightline, the mirrored fold and this contract.
- [`tests/city/render_budget.gd`](../tests/city/render_budget.gd) runs windowed with
  [`run_budget.py`](../tests/city/run_budget.py). It records renderer counts at the
  eight live-capture stations and compares them with a baseline. Raw counts and
  captures stay with the private local evidence.
- OBSERVED at 1920x1080 against base `f95e9d6`. City-owned objects in frame fell
  from 852 to 299 across the eight stations (64.9%). 3D objects (visible plus
  shadow passes) fell from 3551 to 2998 (15.6%) and draw calls from 4210 to 3657
  (13.1%). Primitives rose 3.3% because pads and cells batch together and cull
  as a whole. All objects, including the HUD canvas, fell from 19925 to 19372
  (2.8%). The courier, the horde and the HUD own most of that count and lie
  outside the city. No station drew more objects in any of the three object counts.
  Station frames and the Residential cutaway captures match the baseline. At most
  1,793 of the 2,073,600 pixels in a station frame differ, and no channel by more
  than 35.
- No frame-time claim is made.
