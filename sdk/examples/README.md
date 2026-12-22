# Creator SDK 0.1 examples

[P6 integrated verification](../../docs/sdk/tasks/06.md) · SDK-A01–12 · [build and verify](../../docs/sdk/build.md#creator-examples)

Two independently authored kits, kept as the source a creator would commit. They are not copies of `Kit.template()`. Build them with the exported Creator Studio command line, never inside this checkout.

| Kit | Source | What is new |
|---|---|---|
| **Lantern Locks** city `canalworks.lantern-locks` 1.0.0 | [lantern-locks/city.json](lantern-locks/city.json) | Seven district names of its own. Districts 2, 4, 6 and 7 fold north of the starting row, so the Court and the extraction steps sit north of the Signal Basin relay instead of east. New heights, cover, spawn, camera and relay offsets for those four districts, and a new facade arrangement. It keeps the compact starter's Moss theme, and districts 1, 3 and 5 keep their starter cells. |
| **Lamplighter Courier** player `canalworks.lamplighter` 1.0.0 | [lamplighter/courier.json](lamplighter/courier.json) and [lamplighter/lantern.py](lamplighter/lantern.py) | Slate palette, Guard shape and a 48-triangle lantern on the **chest** socket. The stock example wears a cap on the head. |

Both kits use the 001 rules (`uss-rules-001`). A kit cannot change rules, statistics or collision. The city changes only the editable layout values the 001 compiler accepts.

## Build them yourself

The part script uses only the Python standard library. It writes a GLB in the [supported subset](../../docs/sdk/characters.md#supported-glb-subset) and gives the same bytes every time. Blender is not needed for this example. Run each Studio command as in [Headless Studio](../../docs/sdk/build.md#headless-studio), with an absolute path to `CreatorStudio.exe` and a fresh output folder.

```powershell
$out = (New-Item -ItemType Directory -Path ../lantern-build).FullName
python -B sdk/examples/lamplighter/lantern.py "$out/lantern.glb"
Invoke-CreatorStudioCheck @("validate", (Resolve-Path sdk/examples/lantern-locks/city.json).Path)
Invoke-CreatorStudioCheck @("pack", (Resolve-Path sdk/examples/lantern-locks/city.json).Path, "$out/Lantern Locks.usskit")
Invoke-CreatorStudioCheck @("cook", (Resolve-Path sdk/examples/lamplighter/courier.json).Path, "$out/lantern.glb", "chest", "$out/lamplighter.json")
Invoke-CreatorStudioCheck @("pack", "$out/lamplighter.json", "$out/Lamplighter Courier.usskit")
Invoke-CreatorStudioCheck @("validate", "$out/Lamplighter Courier.usskit")
```

`python -B scripts/sdk/creator.py --dist <candidate>/Windows --out <new folder>` runs the same commands, each with its own empty profile, and records every result in `cli.jsonl` and `build.json`. To play them, put both files in one folder, open **Content**, choose **Import** and install each file. Then enable both and start **Custom Quick**.

## Provenance

A Claude Code agent wrote both projects and the lantern script for Zero State LLC on 2026-12-19, for private engineering review. The names and geometry are original. No external art, model service or dataset was used. Owner decision (2026-12-19): Zero State LLC holds ownership and rights under the repository [LICENSE](../../LICENSE) (`LicenseRef-ZeroState-Commercial`); manifests keep `"license": "original"` and `"scope": "private"` as required by `contracts/sdk/manifest.schema.json`. Any permissive license for external creators is deferred until a public SDK release.
