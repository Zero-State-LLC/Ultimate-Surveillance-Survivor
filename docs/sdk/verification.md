# Creator SDK 0.1 · engineering handoff

This is an unsigned, local Windows candidate. The accompanying Verification report identifies exact hashes, performance measurements, retained logs and unresolved decisions. The source archive carries an incremental Git history against `b60d198f8c51e2ad16599a15e87cdcbc0f0ace9d`. The shipping decision remains open.

## What changed during integration

The initial audit and reference tapes used `2b17f66050889179a2fbdebe1ff167b9847b7011`. A later upstream commit `b60d198` ported the Civic Seam cast, lamps, directional projectiles, animation and shader changes into the playable encounter. The integration branch merged that commit before final testing. The original city generator, world source, receipt and tape modules remain unmodified. The new arena and compiler have their own identifiers. A creator kit cannot switch to Density or Daily. A skin on Civic Seam still uses a Custom record.

- **City geometry.** Seven linked semantic districts retain their required roles and slot groups. A turn to Lantern Pier and an alternate approach through East Basin make the two examples physically different. Preview and runtime share the same fixed-point compilation. Course reset revalidates the recipe. Unsupported links, stale edits or a failed requested seed return a diagnostic. The generator never substitutes a different seed.
- **Characters.** A player may attach a bounded rigid accessory to an approved socket. Enemies and bosses use editable stock-role recipes. The six-role VAT baker now retains the new walker geometry. The selected Vendor changes opaque finishes and adds optional trim. The mine drawer, amber sign, red slots and their animation indices stay fixed. Each presenter caches at most the stock cast and last selected cast.
- **Windows reference.** Three isolated runs of the unchanged upstream cast at b60d198 produced VAT SHA-256 `dd82f78b30a1e7976964e39af3f9a2ee8df962c6662bcf8ba92483626b5196bd`. It remains the reference for the b60d198 candidate. The SDK Windows target now requires the re-pinned digest below. The older digest in the upstream density document did not reproduce on this host. No artwork or fixture from another architecture was certified on this basis.
- **Re-pin, 2026-12-18.** The encounter characters lane re-pinned the stock VAT in `tests/sdk/actor_horde.gd` to `fd6188ef7e0d4ce51200d3c7d1997781848625f28e59514383bc9f04ea1dafb3`, which the SDK Windows target now requires. That change added timed attack clips, planted walk cycles and three detail levels; see [enemy silhouettes](../art/ENEMY_SILHOUETTES.md). `vat_digest` hashes only the baked VAT position and normal bytes. Three isolated runs, each a fresh stage with its own profile, produced this digest in the density VAT and Tatami VAT tests, and passed the SDK horde pin. The host was Windows 11 x86-64 running Godot 4.7.2 headless. The run logs are kept outside the repository.
- **Independent examples, 2026-12-19.** [`sdk/examples`](../../sdk/examples/README.md) adds creator source for the **Lantern Locks** city and the **Lamplighter Courier**. The city has its own seven district names. Its Court and extraction steps fold north of the relay district. The courier uses Slate and Guard with a 48-triangle chest lantern from a standard-library script. `scripts/verify_sdk.py` builds both twice with the exported Creator Studio CLI into folders outside the checkout. It then has the exported game reject a tampered copy, install both through `inspect_file()`, play Custom Quick and replay it. On f95e9d6, before this change, the unchanged suite ran 48 cases with no failures or differences, and `native.py proof` passed (OBSERVED). On the lane branch on 2026-12-19 the gate passed: both builds gave identical kit digests, and the native `EXTRACTED` digest matched the source and pack runs (OBSERVED). No pin needed changing. Raw output and digests are in the lane report outside the repository. The kits still use the 001 rules.
- **Archive.** Unavailable means the exact dependency set cannot currently be resolved. A replacement kit never rewrites old receipts. The custom archive has separate generations, revision collision checks, a content cap, retained tape budget and restoration checks. Closing a disposable Studio operation returns a ticketed summary. The regular profile and Custom history receive no progress from that operation.
- **Packaging.** The first Studio repeat export differed in the root node identifier of the compiled scene. Pinning that identifier removed the difference. Two independent clean builds of the integrated cast produced identical program files, packs, examples, notices, manuals and complete ZIP bytes. The checked package contains no external mod code or supplied music track.
- **Review.** Separate world, actor, Studio and integration work was followed by checks of schemas, navigation, art and runtime behavior. Issues addressed included the exact last choice in a replay, companion role collisions, stale selections, repeated imports, preview scale, functional launch results, missing-kit recovery and large-text visibility. Automated input is distinguishable from a human playthrough.

- **Gate repair, 2026-12-21.** PR #55 brought `scripts/sdk/build.py` to `main` without the matching change to `scripts/audit_package.py`. On `2d8e300` the one-line gate stopped at `build`, and the package audit rejected the R6 Windows package. Restoring that change fixed both. `tests/test_sdk_build.py` now checks the builder against the audit in hosted CI without an editor.

## Local work graph

| Task | Evidence | Open boundary |
|---|---|---|
| [P0 baseline](tasks/00.md) | [Review](review.md), historical receipts, plan and live resume checks | Retain local tickets while the upstream repository is public |
| [P1 contracts](tasks/01.md) | [Schemas](../../contracts/sdk/README.md), wire, packages, library, schema mutation and CLI round trips | Rights declarations require a separate owner check |
| [P2 city](tasks/02.md) | world, world_view, world_run, compact_run and composition checks | New role graphs and terrain need another compiler version |
| [P3 actors](tasks/03.md) | actor, actor_player, actor_glb, actor_horde, actor_boss, actor_preview and actor_authority | Independent silhouette and motion review |
| [P4 Studio](tasks/04.md) | studio_controls, studio_journey, studio_switches, studio_report and actual sibling process | External creator trials with consent |
| [P5 runtime](tasks/05.md) | menu, content, composition, library, replay, last_choice and two executable proofs | Physical input coverage |
| [P6 qualification](tasks/06.md) | [Build protocol](build.md), [one-line gate](build.md#one-line-gate) with independent example kits, reference, old encounter suite, private review packet | Device, independent review, performance and release remain open. The gate is not yet in hosted CI |

The graph and versioned [design decisions](../adr/0006-creator-sdk.md) began as private engineering records and became public with PR #55. No public issue was created, claimed, closed or reassigned for them. Earlier integration and main refs remain intact. Do not substitute these records for an independent review.

## Recheck a candidate

Run the [build and verification steps](build.md), or the [one-line gate](build.md#one-line-gate) `python -B scripts/verify_sdk.py --editor $editor --out ../sdk-gate`. To check full receipt and tape bytes against the captured baseline, use the reference folders from the evidence packet. Repeat the SDK suite twice with `--only reference replay` and distinct output folders. Supply the full SDK output first followed by these two reruns.

```powershell
python -B scripts/sdk/compare.py ../baseline ../reference ../encounter-results ../sdk-results ../repeat-a ../repeat-b
```

Review the three new results and all error logs before integration. Restore a missing version as described in [operations](operations.md). The original profile is never a destination for importing Custom history. Roll back the feature by relaunching the previous build in its own folder. For source rollback, return to the pinned integration base in a separate checkout.

## Independent review still needed

Use the offline quickstart alone for each first-time creator. Ask them to build a district, fix a broken ramp, attach the supplied part, export and return from a test run. Have a separate player install both files, complete a run, switch revisions and recover a replay. Obtain consent first. Collect anonymous timings, assistance, observed errors and outcomes without profile folders or identifying details. Use the project's existing A14 rubric, A20 comprehension thresholds and physical gamepad checklist independently. Track unresolved observations before any shipping decision.
