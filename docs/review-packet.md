# Private corridor review · #24 · U-15 · Gate 1 · A14

Use this only for authorized local engineering review. Keep all builds, captures, notes and
packets outside the public checkout. No release, redistribution or human approval is implied.

## Operator preparation

Follow [Residential trace](residential-trace.md) to create a fresh native build. In a
restricted workspace create an empty directory for the capture. For example, on Linux
from the repository root run

```sh
mkdir -m 700 ../corridor-cards
../trace-build/Linux/CivicPulse.x86_64 --resolution 1920x1080 -- --cards "$(realpath ../corridor-cards)"
python3 -B scripts/review_packet.py --cards ../corridor-cards \
  --encounter ../trace-build/encounter.json --out ../corridor-session
```

Wait for the native process to exit successfully and inspect its log before packaging.
On Windows use the corresponding Windows executable and an absolute capture directory.
Choose a fresh output name each time. Use a restricted local account or directory ACL.
The tool requires ordinary files and a new output directory with an existing parent.

Keep `operator.json` separate. It maps review labels to the capture names and SHA-256
digests, the encounter report digest and the reported host binary and pack digests.
Verify those against the build used for capture and play. Retain the source commit,
settings, hardware, logs and scenario details separately per the
[benchmark protocol](benchmark-protocol.md). The report has no per-frame signatures.
A packet cannot establish that a folder came from that build. Use only trusted, fresh
native captures. The tool checks the selected files, dimensions, PNG chunks and scanlines,
and baseline JPEG headers and markers. It cannot fully decode JPEG entropy or detect
identifiers drawn into the scene. Inspect every frame before use.

| Labels | Actual capture |
|---|---|
| A01–04 | Trace ticks 0, 20, 82, 150 |
| A05–08 | Second trace ticks 65, 205, 289, 291 |
| A09–17 | Workshop ticks 8, 20, 130 under Performance, High and enlarged reduced High |
| A18 | Residential Wedge in the district route at tick 55 |
| A19–21 and A22–24 | Matched cover approach, cutaway and recovery on Performance and High |
| B01–40 | Workshop High ticks 3–120 every third tick |
| C01–08 | Residential Wedge district route ticks 56–63 |
| D01–12 and E01–12 | Same approach every four ticks, Performance and High |

## Session

1. Obtain consent and assign an anonymous code. Give the reviewer access only to a copy
   of `review/` and a supervised local session running the same native build with no
   capture flags. Hide source, previous ratings, operator materials and build paths.
   The gameplay HUD remains intact.
2. Open `index.html` locally with JavaScript enabled. Have the reviewer play first,
   including listening and muted passes. The gallery contains silent samples from
   separate scenarios. Playback intervals are approximate and cannot measure frame pacing.
3. Collect the completed copy of `rubric.md` privately. Keep consent records separately.
   Record missing evidence and blockers. Do not substitute scripted playback for real
   players, listening or the independent comprehension study.

This is a 1080p preliminary corridor candidate only. Final matched cards, target hardware,
independent ratings and the [acceptance gates](../specs/acceptance.md) remain separate.
No totals or verdicts are generated.

## CLI checks

The [delegated test seam](../specs/product.md) is native capture packaging. Run
`python3 -B -m unittest discover -s tests -p test_review_packet.py` from the repository root.
Temporary synthetic inputs exercise packaging and rejection only. They provide no native
rendering, browser playback, device or human evidence.

## Hosted engineering packet

The hosted job runs the same builder after capture. The short-lived corridor-review artifact contains only the review folder contents. Open index.html locally after extraction. The operator mapping stays in residential-trace alongside the native receipt. These are public CI engineering views. Keep individual human responses and any device or reviewer information private. Provide a separately verified local playable build for the interactive tasks. No executable is in either artifact.
