# Ultimate candidate 001

This binding of the [interfaces](interfaces.md) applies only to [Ultimate](../docs/adr/0005-implementation.md). [Mechanics](../specs/mechanics.md) and [tuning](../specs/tuning-and-encounters.md) govern semantics. The [numeric table](gameplay-v3.json) remains the sole tuning input. This contract fixes its representation before the first implementation. No prior Ultimate tape is being migrated.

## Identity and bytes

Use exactly the fields of the [Kernel identity](interfaces.md#kernel). These version bindings come from the table's `identity` object.

| Wire | Table key | Value |
|---|---|---|
| rulesetVersion | ruleset | uss-rules-001 |
| contentVersion | content | uss-content-001 |
| arenaVersion | arena | uss-civic-seam-001 |
| generatorVersion | generator | uss-worldgen-001 |
| commandVersion | commands | uss-command-001 |
| replayVersion | replay | uss-replay-001 |
| profileVersion | save | uss-save-001 |

The receipt envelope uses `uss-receipt-001`. Keep the `ultimate-v3` namespace. Mode is `quick`, `standard` or `daily`, difficulty and loadout are keys of `difficulty` and `weapons` respectively. Daily requires `normal`. Practice and rehearsal have no ranked promotion. The shell supplies a checked date and resolved seed before reset. Daily uses the unsigned first eight SHA-256 bytes, big-endian, of the canonical object with the seven version fields above plus `mode="daily"`, `difficulty="normal"` and `date="YYYY-MM-DD"` (Gregorian UTC). This avoids recursive seed or recipe inputs and keeps the day common across loadouts.

- Encode the seed and RNG words as unsigned decimal strings from `"0"` to `"18446744073709551615"`. Entity IDs are positive decimal strings sorted numerically, with no reuse. No signs, padding or whitespace. Compare by digit count then bytes if the host lacks unsigned integers. Never pass these values through a JSON float.
- Canonical wire data uses UTF-8 without BOM or terminal newline, object keys sorted recursively by UTF-8 bytes, compact separators, schema-defined arrays, literal booleans/null and shortest decimal signed integers. Restrict machine keys, tokens and digests to printable ASCII without quote or backslash. Keep localized text out of authority. Reject duplicate keys, unknown fields, wrong types, out-of-range numbers, exponents, fractional tokens and negative zero before any lossy coercion. Hash canonical bytes with SHA-256, lowercase hex. Digests live outside the payload being hashed.
- `contentDigest` pins the full source file `contracts/gameplay-v3.json` with CRLF normalized to LF, including its final newline, SHA-256 `eaa00ec3d9e8cc9692eff0317164d6396d179a2ca610292e94f4b88a8b88f6a5`. The source table has decimals. Parse their text as exact ratios at content load or build time. Neither source decimals nor quality settings become runtime simulation numbers. Keep the source pin fixed across presets.

## Integer conventions

Use 60 Hz, signed Q8 world coordinates (256 units/m) and signed integer intermediates. Check bounds before arithmetic. Only the generator words below wrap. Round exact metres and metres/second to Q8 once, nearest with half ties away from zero. Apply that rounding to percentages except explicit carry rules. Integrate per-axis velocity with signed carry. For velocity `v` in Q8/s, add it to the remainder, advance by quotient truncating toward zero over 60, keep the signed residual. Digest the residual. Full-speed axial movement from rest at 4.5 m/s gives 19, 19, 19, 19, 20 units in the first five ticks, then 1,152 total at tick 60. Normalize axes using integer math once, before integration. Use exact fraction comparisons for sweeps, wall first at equal time then numeric ID. No GPU or engine physics queries in decisions.

Each domain initializes independently with `SplitMix64(seed XOR domain)`. Domain numbers are world 0, director 1, offers 2 and combat 3. Consume four consecutive outputs in order as xoshiro256** state, unsigned 64-bit wrap, logical right shift. No shared mutable stream. Compile consumes only world. Save remaining simulation streams in full. For `bounded(n)` with `1 <= n <= 2^32`, take upper 32 bits `u` from a fresh word. Discard if `u >= 2^32 - (2^32 mod n)` and draw again. Otherwise return `u mod n`. This is draw rejection, never a retry of an invalid map.

The independent [reference vectors](../scripts/check_candidate_001.py) fix the expansion constants and transition. World seed `"0"` starts with `11091344671253066420`, `13793997310169335082`, `1900383378846508768`, `7684712102626143532`. Four successive `bounded(7)` calls give `[2,4,5,2]`. With the maximum seed expect `[3,4,2,5]`. Canonical command bytes below hash to `2a317aa1d2ad61d546e3c9955da110e93e31691896926956707164ef25ee6f74`.

```json
{"choiceId":null,"dodge":false,"interact":false,"moveX":127,"moveZ":-127,"targetCycle":false,"tick":1}
```

## WorldRecipe

`WorldRecipe.compile(request)` is pure and runs before play. The request has exactly `generatorVersion, arenaVersion, seed, mode, sourceDigest, contentDigest`. The source digest identifies the pinned authored recipe input. Verify both digests against local trusted inputs. A request cannot specify a path. The compiler selects among finite legal variants, makes one attempt and rejects any invalid result. No substitute seed. One attempt is the retry bound for 001.

`WorldRecipe.validate(recipe)` independently checks a materialized recipe. Both calls return `{ok:true,recipe,recipeDigest}` for an admitted value or `{ok:false,error:{code,path}}`. Keep errors stable by schema path and offending ID. Return the first in validation order. No partial recipe escapes. Compute `recipeDigest` over the complete canonical recipe including request identity and source pins. Reset checks this digest against the identity and the result of trusted compilation. Reject a self-consistent but substituted input.

| Check in order | Required public facts and rejection cases |
|---|---|
| Identity and shape | Request fields, stable sorted records and references, known versions, unique IDs, bounded integer extents, no dangling IDs. |
| Registration | Seven named districts, sectors, walkable surfaces with XZ bounds and height, links with endpoints, direction, gate and height profile. Require legal landings, slope and clearance. No implicit jump between levels. |
| Solids and cover | Shared axis-aligned bounds, vertical extents, cover masks and activation conditions. Reject positive-volume overlap of simultaneously active solids, including closed gate against column or Camera mount. Check intersections across chunk seams. |
| Sockets and placement | Registered start, Camera and Relay sockets and directed edges, objective and boss slots, spawn slots, exit zones. Require legal grounded placement, access, spawn clearance and advance warning for visible arrivals. Runtime rechecks occupancy and player-relative spawn constraints. |
| Routes | Verify a traversable path with clearance and prerequisites in progression order, with optional content unavailable. Require three core contracts, Daemon, Court, Moderate and primary Phoenix exit. Check alternate exits under their stated conditions. Include Quick shortcuts and Standard/Daily connectivity. An abstract edge through a wall fails. |
| Presentation | Stable chunk coordinates, asset references and registered transforms. Sort chunks by numeric X then Z, records by stable ID, edges by numeric endpoint pair. Preserve meaningful path and polygon order. Keep material bytes and quality selections in the presentation manifest. |

The city compiler owns concrete record schemas, versioned fixtures and typed error catalog in [Compile and validate a seeded connected city recipe](../.scratch/ultimate/issues/U-03.md). Require those before gameplay consumes a recipe. Keep one geometry authority. Ultimate world XYZ projects to Godot XYZ divided by 256, +Y up. A 128 m chunk owns a point by `floor(x/32768), floor(z/32768)`, including negatives. X values `[-32769,-32768,-1,0,32767,32768]` belong to chunks `[-2,-1,-1,0,0,1]`. Ownership is half-open. Index crossing solids in every touched query region and deduplicate by ID. Streaming never deletes collision or sensing facts.

## Kernel and presentation

Keep the [ten phases and public methods](interfaces.md#authoritative-tick-sequence) intact. Reset atomically admits identity and recipe at tick zero. A failed reset leaves the previous run intact. A rejected step, paused shell, snapshot, forecast, receipt read or presentation call cannot advance counters, RNG, allocator or queues. Accept exactly one normalized command at the next tick. Only a pending offer admits its valid choice with fresh neutral controls. Reject progression after terminal. Hash the complete authority after settlement, including pending effects and residuals. Exclude the digest itself and derived receipts. Order events as specified in the interfaces, support replay-safe consumption and expose committed fields and forecasts from the same geometry queries.

`Renderer.present(snapshot, events, quality)` receives immutable values. Keep actor feet, field edges, cover, warnings and attribution registered at every preset. Interpolate visuals only. Deliver all accepted tick events in order even across a render gap. Bind worker results to run generation, recipe digest and chunk request generation. Discard stale work and install on the main thread. Never suppress tactical facts on an unloaded chunk.

Only the **legacy test adapter** maps snapshot `(x,y,height)` to `(x,height,-y) × 3/160` metres. Divide raw legacy Q8 by 256 first only when consuming unprojected values. Preserve legacy defects and signed seed conventions in the oracle. Retire this adapter from shipping. Changes to authority, ordering or rounding after this binding require a new ruleset, migration note and independent fixtures. Bump the affected content, generator, arena or wire identities when their meaning changes. Preserve every prior expected digest.
