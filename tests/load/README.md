# U-20 Linux headless simulation measurements

This A12/A15 engineering probe exercises the exported encounter data pack through Godot's Linux editor runtime. From the repository root, supply a verified pack and a new output directory.

```sh
python3 -B -m unittest discover -s tests/load -v
python3 -B scripts/encounter_load.py build/Linux.pck build/uss-samples
```

The runner warms one process for at least 60 wall seconds on the Phoenix route. It then runs Standard seed 20261212 with Chorus on Assist to Phoenix Steps, Service Gate and Transit Exit, including all jobs and both bosses. These scripted runs share their opening inputs. The script checks every command interval and both original U-14 ordered-event and terminal state digests before reporting timings.

- One sample times a call to the accepted-input driver including input selection, authoritative simulation, returned snapshots and events. Seven frozen upgrade decisions per run contribute samples without advancing the clock. Timings in microseconds use nearest rank. The `p999` key represents the 99.9th percentile. Reset, trace hashing and measurement I/O are outside the sample. Process CPU seconds include those last two costs and use Linux user plus system ticks.
- The CSV includes the surface, live enemies, forecast and event counts. It records resident pages and Godot static allocation bytes at input 1, every 120 inputs thereafter and the last input. Zero memory entries between those samples mean unmeasured. RSS includes engine allocations. The reported peak is a sampled maximum.
- A second process measures headless MultiMesh setup across six recipe chunks. The dummy renderer can discard transforms. The probe measures CPU calls, with no evidence of actual display, upload cost or VRAM usage.
- The second process also times 24 calls per scale to the production Director's coordination pass. A synthetic shared squad of Drone and Vendor templates spans seven pads. This stresses perception, steering and actor separation above gameplay caps. It excludes spawning, combat, player movement, scene updates and rendering. The digest covers final actor state. The maximum and 99th percentile coincide at this small sample count.

The pack digest identifies the measured input. Shared Linux scheduling, thermal state and competing work can affect wall times. Renderer scale, VSync, GPU timings, native Windows release performance, cue readability, quality matching, the 30-minute soak and A18 hardware validation remain open. No frame-rate qualification follows from this probe.

## Observations on the recorded Linux pack

[Summary](summary.json) identifies the build, runtime, unpaced CPU totals and hardware. [Samples](samples.jsonl) preserves the ordered wall times with one memory reading at the start of each block of up to 120 inputs. A fresh run also writes full per-input CSV files.

| Standard route | Commands | p95 ms | p99 ms | Max ms |
|---|---:|---:|---:|---:|
| Phoenix Steps | 12,171 | 0.606 | 0.752 | 3.046 |
| Service Gate | 14,041 | 0.640 | 0.841 | 2.371 |
| Transit Exit | 14,743 | 1.824 | 3.208 | 9.736 |

After the 60.017 s warmup, sampled process RSS held at 126,095,360 bytes across all three runs. Transit showed higher costs even on the shared opening and in empty encounters, so these measurements cannot isolate an exit-specific cause. Its ten-enemy samples reached p99 4.330 ms. These runs cover one loadout and one seed.

The synthetic 1,000-actor coordination pass alone reached 198.860 ms median, up from 60.126 ms at 500. A likely contributor is `Director._free`, which scans every actor for each candidate movement even though only actors on the same surface can block each other. Try grouping live actor references once per surface in original order at large squad sizes. Keep the per-actor iteration and immediate updates intact. Compare the four stress digests and three U-14 replay pairs, then rerun normal-density timings to check grouping overhead. This is a hypothesis pending matched measurements.

## Indexed coordination

The follow-up uses two-metre cells above 32 actors. The outer actor order stays
fixed. Each move checks its own cell and eight neighbours, then updates the
index before the next actor moves. The candidate's maximum single-tick step
is below one metre and separation tests use a one-metre radius. For all four
stress sizes the final actor snapshot matched the pre-index SHA-256 after
24 ticks. The CI probe checks those digests, including patrol and yield state.

[Follow-up measurements](indexed.json) cover pack bd22c8a with concurrent
balance and regression work on the host. The 1,000-actor median was 31.837 ms
with a 34.581 ms p95. All three extraction state and event digests matched.
Phoenix p99 rose to 12.155 ms while Service and Transit measured 1.729 and
1.758 ms. The runs had different host loads and ordinary campaign densities
do not enter the new path. These timings cannot establish a comparison for
normal play. GPU time, sustained memory, native Windows and A15 remain open.
