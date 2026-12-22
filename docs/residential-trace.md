# Civic Pulse • Residential trace

**Hold a Camera field for half a second. Lose contact, defeat both Vendors and return to the starting ring Hidden.** Entering a field is a choice. Leaving early resets the 30-tick transfer. A completed transfer stays with you. Standing in the red disks when the countdown ends costs HP, even if the Vendor has fallen. Movement and dodges can avoid the announced impacts. Pick one target to build Focus and watch the next launch spend Sync.

This short unranked engineering exercise ends at death, Lockdown or successful delivery, in that order. Lockdown ends this exercise because there is no Daemon here to release it. No campaign progress, historical data, player profile, hardware clearance or district approval follows from this study.

## Run from the repository root

With the [locked archives](u01-oracle-and-shell.md) and a fresh output path run

```sh
python3 -B scripts/verify_encounter.py --engine ../cache --out ../trace-build
```

The packaged game opens on the title screen. Start Quick, pause with Esc or Start and press N or LB to switch to Residential trace. For an editor session with Godot 4.7.2 and no templates, stage a fresh directory using

```sh
python3 -B -c 'from scripts.verify_encounter import stage, Path; stage(Path("../trace-editor").resolve())'
godot --path ../trace-editor
```

Use WASD, arrows, the left stick or D-pad. Space, right click or A dodges. Tab, left click or X cycles targets. Escape, Enter or Start pauses and resumes. Release movement and action controls before resuming. R or Y restarts. M or Back toggles sound. While paused or after a result, Q or B quits the game.

Append `-- --high` for the higher detail preset. With an existing output directory, `-- --cards /absolute/output` drives the actual native scene through the capture route. Four frames cover spawn, incoming forecasts, field contact and the return after a dodge. A second route records incoming damage and Sync at tick 65, Observed at 205, recovery at 289 and completion at 291.

## Network practice

While paused or after a result, press N or LB to switch exercises. At the very start, use N or the gamepad button assigned to Select exit. Alternatively start with `-- --network`. Move within 2 m of a Camera or Relay. Hold Interact for one second to suppress it for two seconds. Release, leave the circle or take damage to cancel a hold. To spend a shot on the node, hold Interact and tap Cycle target. With default controls, hold E and tap Tab or left click, or hold RB and tap X. Each hit removes one integrity. A Camera needs three hits and a Relay needs four. Camera destruction permanently reduces coverage, costs 150 Exposure once and raises the recovery floor by 50 until the 500 cap. The [alert rules](u06-alerts.md) describe how a disabled link changes incoming pressure.

The `civic-network-002` practice identity opens all seven lab pads, including the two normally gated approaches. It uses the unbranched duration in [tuning](../specs/tuning-and-encounters.md). The 180-tick table value applies to Jammer, which the [node probes](u06-nodes.md) test separately. No branch is earned here. Practice continues through Lockdown and Blackout. Death and retry still apply. Nothing unlocks or grants rewards in the title. The graph, commands and marks are fictional.

Independent review found that pressing interact outside a circle consumed targeting input and that a previous auto-shot could leave the displayed deadline stale. [Intent tests](../tests/network/intent.gd) reproduced both. Controls now reserve the action only for a valid target, and the node display takes its deadline from Pulse. The [input probe](../tests/network/controls.gd) exercises the actual shell, including suppression expiry, permanent loss and switching exercises. The [Blackout route](../tests/network/blackout.gd) traverses seven districts by command, destroys all 14 Cameras and keeps moving after exactly one award. The [Network HUD](../lab/encounter/signals.gd) and gameplay scripts use original geometry and text. The indicator gives straight-line direction and cannot plan routes around corners.

## Integration and verification

The study uses Standard seed 20261212, Normal and Civic Pulse. [Encounter](../game/encounter.gd) combines [movement](u04-movement.md), [contact](u05.md) and [combat](u07.md) under the study identity `residential-trace-002`. The composed digest includes the study, counters, pending attacks and settled state. Preserve older receipts separately. The lab reuses Civic Relay's public district presenter and script UIDs, adds original procedural Vendor meshes, synthesized cues and a HUD, and uses the isolated ultimate-encounter-test profile. [Input hashes](../tests/encounter/evidence/inputs.json) identify the recipes and modules. These original Zero State development inputs come from this repository. No third-party city data, legacy pack, commercial clearance or release grant is included.

The first failing composition probe could not load Encounter. The first movement-only result lacked signal progress. The first return route cleared both Vendors without ending the exercise. The [corrected replay](../tests/encounter/check.gd) checks detached state, command admission, phase order, acquisition, delivery at tick 215, terminal freeze and all intermediate snapshots and events. The [terminal tests](../tests/encounter/settlement.gd) exercise two one-tick variations at Lockdown. Independent review also caught a lost target lock, stale Confidence on destruction, disappearing final hit feedback and summary-only replay comparison. Regression checks exercise each correction.

[Linux editor results](../tests/encounter/evidence/editor-packs.json) cover 21 runs across staged source, Windows and Linux data packs. The [registration test](../tests/encounter/registration.gd) checks 100 Standard seeds. The local editor reported TCP listener errors during import and pack export. Both pack bytes matched and the test processes ran cleanly. Use the [hosted run](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/actions/runs/49031047031) for separate template and desktop checks. Software rendering cannot qualify device timing, physical controls, player comprehension or Gate 1.

The integration owner used the pinned Pocock skills with the existing tracker, single domain and delegated public test seams. Reversible study decisions used that delegation. No human interviews or approvals were simulated. Check live #14 and #16 before starting dependent tickets. #24 remains isolated for independent Gate 1 review.

## Hosted checkpoint

At [86167ee](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/commit/86167eea232a9760e02286216f8220098858b36b) Ubuntu verified the pinned archives, produced the two unsigned desktop builds, started the Linux executable and matched both study packs to the local SHA-256. [The push check](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/actions/runs/49031041921) verified the live graph. The first four native screenshots used OpenGL fallback after a missing Vulkan surface extension. The follow-up workflow selects the software Vulkan driver, checks Forward+ startup and rejects engine errors. Keep that evidence distinct from hardware performance and the independent human review.

## Input and step timing review

At bf7f3f7, independent keyboard replay through the staged scene reproduced two missed conditions. Consecutive Tab taps selected 126 twice, and holding Space through pause allowed resume. [The input test](../tests/encounter/controls.gd) now requires 126 then 125, neutral release before resume, and a 215-tick keyboard delivery. The shell uses held levels for pause admission and non-echo button presses for accepted gameplay commands.

[Raw elapsed microseconds](../tests/encounter/evidence/step-times.jsonl) from the independent Linux x86_64 source probe at bf7f3f7 contain launch, trial, initialization time and 215 step times per row. Three fresh Godot 4.7.2 headless processes each played the same route 13 times. For trials 1–12 pooled within each process the nearest-rank p95 values were 1049, 1194 and 813 µs. The p99 values were 1735, 2075 and 1482 µs. The [repeat probe](../tests/encounter/timing.gd) brackets Encounter.step only. These measurements include scheduling, omit rendering and lack the duration and hardware calibration required by A15.

The queued-input regression failed first with the second lock still on 126 and both pause checks false. After the fix, all eight probes matched on source and both locally exported data packs. The packs both hashed to `a9c4eaaa1d0e4add072b996f9a6628b27f89eba8aa99ae7b157fed93f1f3996e`. The return tape remained unchanged. These exports had the same local listener diagnostics.

## Forward+ review

[The second capture](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/actions/runs/49031386857) used Vulkan 1.4.318 Forward+ with llvmpipe. At tick 20 the two Vendor warnings showed 29 ticks remaining, rounded to 0.48 s. At 82 the field turned gold with Confidence 360 and Exposure 60. At 150 the contact was lost, Confidence was 114 and Exposure was still 78. Independent agent review confirmed cue agreement and found a clipped Vendor nameplate and a misleading range prompt.

The revision raises low nameplates, reports the distance to the closest field edge instead of the rectangle center, and distinguishes an active shot from a search. [Street detail](../lab/encounter/street_detail.gd) is an original procedural mesh for this isolated lab. One surface batches crossing pads, drain grates, utility repairs, bus markings and the foundations beneath the shop fronts. The geometry is presentation only. It does not add collision, sensing or distribution rights for external assets.
