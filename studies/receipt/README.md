# Service Seam · Return policy

C4 · M4 · A03, A05, A06, A12 · Private engineering study `uss-study-receipt-001`

## Decision and acceptance seams

The [product testing decision](../../specs/product.md#testing-decisions-and-seams) and
[agent contract](../../AGENTS.md) delegate reversible study choices. The public
`reset / step / snapshot / digest` seam tests a real attack, movement, contact and
ordered outcomes on accepted commands. It cannot judge whether a player understood
the warning. The standalone shell consumes those snapshots for a keyboard and
capture check. Human interpretation and adoption remain open. This is the
delegated adaptation of the pinned TDD skill's live confirmation step.

## Play

Use the Godot 4.7.2 editor executable and a staged Civic Pulse pack. The study
scripts stay outside the pack. Run from the repository root with the editor and
pack paths in `GODOT` and `CIVIC_PCK`. In a fresh PowerShell session use

```powershell
$profileRoot = (New-Item -ItemType Directory -Path (Join-Path $env:TEMP ([guid]::NewGuid()))).FullName
$env:APPDATA = $profileRoot
$env:LOCALAPPDATA = $profileRoot
$pack = (Resolve-Path -LiteralPath $env:CIVIC_PCK).Path
$play = (Resolve-Path -LiteralPath studies/receipt/play.gd).Path
& $env:GODOT --audio-driver Dummy --main-pack $pack --script $play
```

Press **Enter** to begin. Reach the dashed Service gate within 30 seconds.
**WASD** or **arrows** move, **Space** dodges, **P** pauses, **M** reduces
motion and **Esc** quits. **R** restarts at the refuge. **Tab** restarts with
the other attack. Hold **D** in both versions to compare the direct approach.
Try backing away when the rim fills or passing below it with **S** then **D**.

## What changes

Standard seed `20261212` uses the admitted Civic `uss-rules-003` movement
identity, normal difficulty and world generator 002. The study has its own
snapshot and digest. It never opens the run archive, grants rewards or posts
scores. No existing tape, rule or packaged entry point changes.

- The Courier walks to the refuge through 1,705 accepted movement ticks. Only
  movement runs during approach. The contact and combat drill starts here.
  This is one stationary Vendor in sector 14, a Ghost Step Courier and a
  practice endpoint at slot 120. There is no firing, extraction hold or score.
- Stock Roles acquires the Courier and warns on tick 1,706. Its regular 2 m
  disk resolves 48 ticks later. In the mine trial that exact forecast becomes
  the sole placement at (−1, 4, 64) m. This fixed point and single source
  limit the sector to one active mine, below the two-mine ceiling. Placement
  cannot follow the player. Tests measure clearance from spawns, slots,
  ramps and solids and walk the open south lane.
- The receipt arms on tick 1,754. First contact with the closed 2 m disk
  commits a 30-tick warning. Roles resolves the actual hit, evasion or miss
  and consumes the attack. An untouched mine expires before entry checks
  on tick 2,234. A committed warning finishes even if its deadline crosses
  that boundary. Arrival, leaving Service or timeout ends the drill.
- Movement owns the 10 damage-protected ticks. Contact owns 30 concealed
  ticks. The HUD reports each separately. Contact is local with Sync
  disabled. No network or progression runs in this exercise.

The staged city, rain, lighting, Vendor and Courier retain their own sources.
`street.gd` builds an original enameled case, feed roller and marked folded
paper from box primitives. The paper rises as the receipt arms. The rings
project the same fixed-point ground radii used by the drill. The shell is
silent. No imported artwork, music, generated binaries or reference pixels
are needed.

## Reproduce

```powershell
foreach ($name in 'test.gd','keys.gd') {
    $script = (Resolve-Path -LiteralPath "studies/receipt/$name").Path
    & $env:GODOT --headless --audio-driver Dummy --main-pack $pack --script $script
}
& $env:GODOT --headless --audio-driver Dummy --main-pack $pack --script $play -- --smoke --reduced
& $env:GODOT --audio-driver Dummy --main-pack $pack --script $play -- --capture (Join-Path $profileRoot 'frames')
```

To test staged source, substitute `--path $stage` for `--main-pack $pack`
using the staged encounter directory with `project.godot`. Check exit status,
diagnostics and the final PASS line. The last command writes ten native
frames. Headless smoke compares the same ten checkpoints without image output.

### Observed on the C0 donor at edd6f0f

The stock disk hit the stationary Courier for 10 HP. Walking east avoided
that shot but triggered the mine on tick 1,774 and lost 10 HP on tick 1,804.
Bait and bypass both reached the gate with 100 HP. Dodging on approach step
89 left 90 HP while concealed. Step 90 evaded the blast with one protected
tick remaining. Storefront Camera 80 independently confirmed raw contact
through concealment and detection when it ended.

Three passes on each of staged source and the Windows PCK matched across
25 checkpoints. The combined state and ordered-event SHA-256 was
`b12352e5805572fd23c00650acc970ddbb6d26800836580f68c1816fdea5b63c`.
The ten view checkpoints matched between reduced source and normal pack.
Synthetic keyboard input and focus-loss checks passed on both. Human fairness,
comprehension, controller, performance and adoption gates remain open.
Keep this experiment opt-in.
