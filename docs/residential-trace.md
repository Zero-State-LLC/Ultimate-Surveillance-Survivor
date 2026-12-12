# Civic Pulse • Residential trace

**Hold a Camera field for half a second. Lose contact, defeat both Vendors and return to the starting ring Hidden.** Entering a field is a choice. Leaving early resets the 30-tick transfer. A completed transfer stays with you. Standing in the red disks when the countdown ends costs HP, even if the Vendor has fallen. Movement and dodges can avoid the announced impacts. Pick one target to build Focus and watch the next launch spend Sync.

This short unranked engineering exercise ends at death, Lockdown or successful delivery, in that order. Lockdown ends this exercise because there is no Daemon here to release it. No campaign progress, historical data, player profile, hardware clearance or district approval follows from this study.

## Run from the repository root

With the [locked archives](u01-oracle-and-shell.md) and a fresh output path run

```sh
python3 -B scripts/verify_encounter.py --engine ../cache --out ../trace-build
```

Run the unsigned Linux/CivicPulse.x86_64 or Windows/CivicPulse.exe from that build with its adjacent pack. For an editor session with Godot 4.7.2 and no templates, stage a fresh directory using

```sh
python3 -B -c 'from scripts.verify_encounter import stage, Path; stage(Path("../trace-editor").resolve())'
godot --path ../trace-editor
```

Use WASD, arrows, the left stick or D-pad. Space, right click or A dodges. Tab, left click or X cycles targets. Escape, Enter or Start pauses and resumes. Release movement to resume. R or Y restarts. M or Back toggles sound. Q quits, as does B while paused or finished. Append `-- --high` for the higher detail preset. With an existing output directory, `-- --cards /absolute/output` drives the actual native scene through the capture route. The four frames cover spawn, incoming forecasts, field contact and the return after a dodge.

## Integration and verification

The study uses Standard seed 20261212, Normal and Civic Pulse. [Encounter](../game/encounter.gd) combines [movement](u04-movement.md), [contact](u05.md) and [combat](u07.md) under the study identity `residential-trace-002`. The composed digest includes the study, counters, pending attacks and settled state. Preserve older receipts separately. The lab reuses Civic Relay's public district presenter and script UIDs, adds original procedural Vendor meshes, synthesized cues and a HUD, and uses the isolated ultimate-encounter-test profile. [Input hashes](../tests/encounter/evidence/inputs.json) identify the recipes and modules. These original Zero State development inputs come from this repository. No third-party city data, legacy pack, commercial clearance or release grant is included.

The first failing composition probe could not load Encounter. The first movement-only result lacked signal progress. The first return route cleared both Vendors without ending the exercise. The [corrected replay](../tests/encounter/check.gd) checks detached state, command admission, phase order, acquisition, delivery at tick 215, terminal freeze and all intermediate snapshots and events. The [terminal tests](../tests/encounter/settlement.gd) exercise two one-tick variations at Lockdown. Independent review also caught a lost target lock, stale Confidence on destruction, disappearing final hit feedback and summary-only replay comparison. Regression checks exercise each correction.

[Linux editor results](../tests/encounter/evidence/editor-packs.json) cover 21 runs across staged source, Windows and Linux data packs. The [registration test](../tests/encounter/registration.gd) checks 100 Standard seeds. The local editor reported TCP listener errors during import and pack export. Both pack bytes matched and the test processes ran cleanly. Use the [hosted run](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/actions/runs/49031047031) for separate template and desktop checks. Software rendering cannot qualify device timing, physical controls, player comprehension or Gate 1.

The integration owner used the pinned Pocock skills with the existing tracker, single domain and delegated public test seams. Reversible study decisions used that delegation. No human interviews or approvals were simulated. Check live #14 and #16 before starting dependent tickets. #24 remains isolated for independent Gate 1 review.

## Hosted checkpoint

At [86167ee](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/commit/86167eea232a9760e02286216f8220098858b36b) Ubuntu verified the pinned archives, produced the two unsigned desktop builds, started the Linux executable and matched both study packs to the local SHA-256. [The push check](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/actions/runs/49031041921) verified the live graph. The first four native screenshots used OpenGL fallback after a missing Vulkan surface extension. The follow-up workflow selects the software Vulkan driver, checks Forward+ startup and rejects engine errors. Keep that evidence distinct from hardware performance and the independent human review.
