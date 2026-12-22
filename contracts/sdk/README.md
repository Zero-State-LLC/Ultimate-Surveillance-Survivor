# Creator SDK 001 data contracts

[P1](../../docs/sdk/tasks/01.md) · SDK-A01–03, A08, A12 · [Runtime interfaces](interfaces.md)

For offline editor checks, register the nine sibling JSON Schema 2020-12 files by their `$id` before validating. The `uss.invalid` identifiers name local schemas. Never fetch them. These schemas describe the private SDK 0.1 wire format. Studio's editable drafts may still contain invalid placements.

| Schema | Value to validate |
|---|---|
| [Project](project.schema.json) | A complete project ready for validation. Its manifest type selects the declaration. |
| [Manifest](manifest.schema.json) | Metadata, private scope, SDK and rules versions, provenance and up to three exact dependencies. |
| [Pin](pin.schema.json) | One dependency or locked revision. The hash covers the canonical project bytes. |
| [City](city.schema.json) | Seven ordered districts with grid coordinates, offsets and appearance. |
| [Character](character.schema.json) | One stock role and its matching rig. Only the courier accepts a cooked part. |
| [Kit](kit.schema.json) | The complete `.usskit` file, including its project digest. |
| [Diagnostic](diagnostic.schema.json) | A failed SDK result. Read the JSON after the CLI's `USS_SDK ` prefix. |
| [Lock](lock.schema.json) | The resolved package list, compiler and three digests. |
| [Run](run.schema.json) | A Custom history entry. The identity is inside the receipt. An empty tape marks a retained summary. |

## Checks that require the engine

- **Bytes and integrity.** [Wire](../../sdk/shared/sdk_wire.gd) limits file size to 262,144 bytes, nesting to 12, separators to 8,192, container size to 2,048 and strings to 1,024 characters. It checks UTF-8 and integral numbers. Packages must exactly match Godot's compact sorted JSON encoding. [Kit](../../sdk/shared/sdk_kit.gd) recomputes SHA-256. A matching digest establishes integrity only. Source credit and distribution rights still require review.
- **Dependencies and locks.** Dependency IDs must ascend, with no repeats or self-reference. Resolution follows exact local pins and rejects cycles, missing revisions, conflicting versions and duplicate slots. The lock hashes the sorted pin list, the rules and content versions with the city plan or stock arena, and the presentation settings separately. Restoration requires the entire rebuilt lock to match.
- **City.** [City](../../game/sdk_city.gd) checks printable, distinct names after trimming and lowercasing, unique cells and orthogonal adjacency for every fixed link. The compiler rebuilds the surfaces, gates, ramps, slots and chunks for the requested mode and unsigned 64-bit seed. Both modes must compile at seed zero during admission.
- **Character.** [Actor](../../sdk/shared/sdk_actor.gd) checks XYZ and triangle triples, millimetre limits per socket and axis, valid indices, nonzero triangle area and use of every point. [GLB cooking](../../sdk/shared/sdk_glb.gd) checks the original local mesh and records its file digest. Replace template credit when adding geometry.
- **Replay.** [Run](../../sdk/runtime/sdk_run.gd) restores the selection, validates the calendar date, decodes the checksummed [UT1 tape](../../lab/encounter/tape.gd) and checks elapsed ticks. Choice frames consume no ticks. Playback regenerates the exact identity, applies accepted commands and compares the whole terminal receipt, including event and state digests. A valid JSON shape alone cannot establish replay eligibility.

## Reproduce the checks

Run from the repository root with Python 3.10 or later.

```text
python -B tests/sdk/test_schemas.py -v
python -B tests/sdk/test_schemas.py --observed <cli-output> <smoke-output>/profiles
```

The first command exercises the schema keywords used here against [fixtures](../../tests/sdk/sdk-001.fixtures.json), individual field mutations and boundary cases. This small standard-library checker operates on test data only. The second command requires existing CLI, source and pack test outputs. It compares `harbor.json`, `city.usskit`, four packaged templates, a paired city, a cooked courier and both complete `verified.json` files. It independently checks the UT1 payload digest and active tick count.

The fixture uses the CLI Harbor project, the package and Studio journey examples, and the Quick replay at seed `20261212` with Chorus on Assist. Its summary retains the observed lock and receipt with the tape removed for the retention case. The diagnostic is an example of a version error. Neither the summary nor the diagnostic represents a new gameplay run.
