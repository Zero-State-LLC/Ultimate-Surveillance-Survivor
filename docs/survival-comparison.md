# Desktop survival games compared

Players choosing a short solo run can already buy any of these three. They test different parts of the same decision. Can I start quickly, keep track of myself and build a character worth another run? Prices below are indicative US base prices in USD, excluding DLC and promotions. Store storage requirements are neither download sizes nor timing measurements.

| Alternative | Time and ease of use | Reliability and safety evidence | Cost and footprint |
| --- | --- | --- | --- |
| [Vampire Survivors](https://store.steampowered.com/app/1794680/) | Minimal controls, escalating waves and permanent progression. Mouse, keyboard, pad and touch offer many entry points. | Steam Cloud and online co-op. [Patch notes](https://steamcommunity.com/app/1794680/announcements/) document attack reliability fixes. A familiar action can still fail under combinations of upgrades. | [4.99](https://gaugedb.com/app/1794680/vampire-survivors/prices), 2,500 MB |
| [Brotato](https://store.steampowered.com/app/1942280/) | Sub-30-minute runs. Six simultaneous items for attacking and separate enemy speed, health and damage adjustments. | [Player reports](https://steamcommunity.com/app/1942280/discussions/0/4030220670862456599/) highlight being able to follow the character in a crowd. Enemy tuning lets players lower the pressure without giving up build decisions. | 4.99, 200 MB |
| [Halls of Torment](https://store.steampowered.com/app/2218750/Halls_of_Torment) | Thirty-minute runs, equipment, quest unlocks and distinctive boss patterns. | Steam Cloud. [Developer updates](https://steamcommunity.com/app/2218750) address late-game slowdown and [support discussions](https://steamcommunity.com/app/2218750/discussions/0/4703539571985488440/) track stability issues. Early play misses the hardest load. | 6.66, 4 GB |
| Ultimate private study | Training, Quick, Standard and a UTC seed. Typed setups and four kits. Camera contact changes the route. | Local replay verification, recovery and private ghosts work offline. No account or remote leaderboard. Lost-device recovery and comparative crash rates remain unknown. | No public price. Windows ZIP 109,817,091 bytes. |

These reports cannot rank security, accessibility, frame latency or crash frequency. No peer executable was purchased or run. Steam review sentiment does not measure reliability.

## Decisions and budgets

* Preserve one-action entry to training. Test recognition of the first Camera and recovery from a wrong turn before adding more settings. Verify interrupted Quit and session-only settings with real menu events.
* Keep the courier and the safe center visible together. In the same 8,440-tick replay, isolating the courier still left 173 enlarged and three standard inner-rim intersections. Reserving the opening removed all sampled intersections. Ask new players to indicate the safe spot before the hit. Record incorrect choices separately from late input.
* Target an unpacked Windows payload below Brotato's 200 MB storage allowance. Measure the sum of archive member sizes. Installer overhead, saves and caches need separate space. The study fits, pending final assets.
* No comparable published launch or interaction timings were available. Proposed local guardrails are median headless initialization under one second over ten fresh profiles and p95 title event handling under one 60 Hz tick. These preserve budget for rendering. The [native A15 limits](../specs/acceptance.md) govern frame time. Measure launch to first usable frame and input to visible change on matched hardware before claiming parity.
* Separate Standard route performance from synthetic crowds. Replay the same late encounter after repeated profile writes. Use [load probes](../tests/load/README.md) and retain slow samples even if all event digests match.
