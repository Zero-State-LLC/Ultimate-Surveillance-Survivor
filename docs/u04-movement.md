# U-04 movement and dodge

## Test plan

Use the [kernel](../contracts/interfaces.md) and [candidate 001](../contracts/candidate-001.md) seams under the delegated design brief. Reset against an admitted recipe. Step typed commands, then observe signed position, carry, exact timers, contacts, ramps, digest and ordered facts. Check focus and choice edges through a shell adapter. Cross-check source and export from the same fixtures. Independent physical device tests, full combat, qualified player reviews and terminal archival are outside this slice. No human interview or approval is implied.

## Runtime

The opt-in [Civic Relay course](civic-relay.md) exercises this movement code on a fresh seeded city with the district presenter, keyboard and gamepad mapping, visual cues, sound and a five-stop timer. It remains outside the title project.

[Movement](../game/movement.gd) owns the phase-three projection of the kernel. Call `WorldRecipe.compile(request)`, then `m.reset(Movement.identity_for(world), world.recipe)`. The convenience constructor defaults to civicPulse and normal difficulty. Reset independently validates the recipe and every identity field before replacing state. A rejected reset or step leaves the old state and digest intact. Snapshot data is detached. Rendering converts XYZ from Q8 to metres only at the presentation boundary. The existing title and historical replay lab stay separate.

- Call `step(command)` once for the next accepted tick. All seven fields in the [command contract](../contracts/interfaces.md) are mandatory. The result carries `ok`, `snapshot` and `events`. Rejections carry `ok=false` plus InvalidWorld, InvalidIdentity or InvalidCommand. The traversal slice has no pending upgrades, so choiceId must be null. Interact and targetCycle are reserved for their owning phases.
- Axis components are signed integers in [−127,127]. The analog disk preserves stick magnitude. Above radius 127 the vector is clamped to unit length. Round each Q8/s velocity directly by squared integer comparison, then integrate each axis with signed carry over 60. Neutral movement retains facing. Spawn faces +X.
- A fresh dodge locks the requested direction or the last nonzero facing. It runs at 3× walk speed, the smallest whole multiple that can meet the locked 3 m Afterimage threshold during 18 ticks. This initial design yields 4.05 m intended travel before clipping. A start at T gives movement through T+17, protection through T+9 and availability at T+75. Timer counts include the current tick. A blocked dash reports its actual net squared distance in Q8 units squared. Later combat can consume this fact.
- [Traversal](../game/traversal.gd) dilates the admitted solids and exposed pad and link edges by the [compiler's 1 m half-width](u03-recipe.md). Active ramp mouths remain open. Standard and Daily start with the open token. Quick also receives quick. An unearned gate is solid. Progression will supply additional committed tokens at tick boundaries. Player input cannot grant a token.
- Sweep the square footprint using exact fraction comparisons. Earliest entering face wins, then lower numeric blocker ID. At a simultaneous corner entry of one box choose X before Z. Contact is legal, penetration is blocked. Drop the blocked axis residual, truncate the contact toward the start and sweep the remaining tangent. At most two independent normals are possible. Test coverage includes an oblique dodge whose endpoint alone misses a collision and an exact corner graze.
- The smaller pad ID owns an exact ramp landing. The linear height profile uses nearest Q8 with half ties away from zero. Player ID 124 follows the highest static slot ID. Phase-three events carry deterministic per-tick ordinal and insertion order. `dodgeStarted` and `dodgeEnded` reference the player, `blocked` identifies a solid or boundary and `groundChanged` identifies the new pad or link.
- [MovementInput](../game/movement_input.gd) is the shell adapter. Feed complete mapped control frames to `sample(command, focused, resume_pressed)`. Empty output means skip the step. Focus loss pauses until neutral controls and a fresh explicit resume. Dodge and target-cycle presses are rising edges. A projected `offer(ids)` blocks movement until neutral controls, one fresh valid choice, then release. The choice frame belongs to the future upgrade consumer. The gate cannot grant rewards or mutate the authority.

The 001 rules receive their first movement binding. The [independent checker](../tests/movement/verify.py) checks projected constants against the locked table. No prior gameplay digest or content identity changed. These original GDScript and Python files, generated Godot script UIDs and synthetic fixtures use no outside game assets or legacy pack.

## Verification

The [checks](../tests/movement/check.gd) run in Godot 4.7.2 with the admitted Windows editor and export templates. From a clean copy of the game directory set `$Source` to its absolute path, `$Out` to an empty evidence folder and `$Godot` to the pinned console binary. Use the isolated tool profile in [U-01](u01-oracle-and-shell.md). Run from the repository root in PowerShell 7. Require exit zero at each step and reject engine warnings or errors.

~~~powershell
$ErrorActionPreference = 'Stop'
$Test = (Resolve-Path tests/movement/check.gd).Path
function Invoke-MovementProbe([string]$Name, [string[]]$Options) {
    $Transcript = Join-Path $Out "$Name.txt"
    $Log = Join-Path $Out "$Name-engine.log"
    & $Godot --headless --log-file $Log @Options 2>&1 | Out-File -FilePath $Transcript -Encoding utf8 -Width 4096
    $Exit = $LASTEXITCODE
    if ($Exit -ne 0) { throw "Godot $Name exited with $Exit" }
    if (Select-String -LiteralPath $Transcript,$Log -Pattern 'ERROR|WARNING|ASSERT|^FAIL ' -Quiet) {
        throw "Godot reported a problem in $Name"
    }
}
Invoke-MovementProbe source @('--path',$Source,'--script',$Test,'--','--matrix')
Invoke-MovementProbe import @('--path',$Source,'--import')
Invoke-MovementProbe export @('--path',$Source,'--export-release','Windows',"$Out/Ultimate.exe")
Invoke-MovementProbe pack @('--main-pack',"$Out/Ultimate.pck",'--script',$Test,'--','--matrix')
python -B tests/movement/verify.py "$Out" --matrix
if ($LASTEXITCODE -ne 0) { throw "Movement route verification failed" }
~~~

For a fast check omit `,'--','--matrix'` from both script argument lists and `--matrix` from the Python command. To audit the committed results run `python -B tests/movement/verify.py`.

### Contact regression

Two independent reviews found that a diagonal sweep could report its final pose as the collision point after sliding past the end of a face. In the [corner regression](../tests/movement/check.gd), the player contacts solid 41 at (−14592, 2310) and finishes at (−14592, 2278). The blocked payload now records the position before the tangent sweep. The snapshot retains the final position. The extra assertion failed against the initial implementation, as shown under red09 in the [regression log](../tests/movement/evidence/regressions.txt). This corrects the first movement candidate before admission. No archived tape changed.

### Matched routes

The synthetic route starts in Residential Wedge and moves east for 107 ticks. Standard and Daily then go south, east and north for 853 ticks apiece, passing Transit Cut and Service Seam to Civic Plaza. Quick goes east for 853 ticks across the shortcut. All modes turn east and walk 325 ticks, dodge 18, then walk 474 into Grid Junction. The comparison checks full movement state and ordered events independently against hand-worked arrival times, residuals and the pinned U-03 recipe matrix. Daily uses a resolved synthetic seed. No UTC qualification is implied.

The [source log](../tests/movement/evidence/source.txt) and [export log](../tests/movement/evidence/pack.txt) cover the same 100 seeds per mode, 0 through 98 and the maximum unsigned 64-bit value. Seed zero runs three times per mode with different snapshot read schedules. Each target passed 306 routes and 891,786 ticks, for 1,783,572 ticks total. Quick takes 1,777 ticks and emits six events. Standard and Daily each take 3,483 ticks and emit ten. See the [receipt](../tests/movement/evidence/windows.json) and [failing test excerpts](../tests/movement/evidence/regressions.txt). Logs use LF for portable comparison. The Windows export pack SHA-256 is `e170233969828b16321738718e51f16d9d8097b62fc5f12fe292d71548a8651f`.

This is movement coverage for [U-04](../.scratch/ultimate/issues/U-04.md), contributing to A02, A04, A05 and A12. Inputs are synthetic. These results do not qualify physical devices, combat, unlocked boss gates, a production route, independent human review, final performance or a release.
