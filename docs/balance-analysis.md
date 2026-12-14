# Balance, Choices & Fairness Analysis · Issue #30 (A06–A10)

**Scope and authority boundary.** This document records the quantitative A06–A10 audit of ruleset `uss-rules-001` / content `uss-content-001` (`contracts/gameplay-v3.json`), cross-OS invariant verification on the current encounter pack (`a97f81f8dc711d4e61682e8fb1c33f6e9efff035d74427a7d1c60abe3056c080`), diagnostic ablation and multi-seed probes on Afterimage and Arc Loom, and the unaided human playtest protocol required before any versioned tuning change.

**Evidence separation.** Four datasets are kept **strictly distinct** throughout this analysis and enforced by automated unit checks in [tests/balance/test_routes.py](../tests/balance/test_routes.py):

1. **Baseline 7,200-attempt matrix** ([tests/balance/grid.json](../tests/balance/grid.json)): 100 consecutive seeds (`20261212`–`20261311`) × 24 builds × 3 policies under [attempt.gd](../tests/balance/attempt.gd) (private JSONL SHA-256 `c20469092cf2e38871ad5b90a1e59a8bc1d631c154acb163bfab0dc15a864bd9`, report digest `aed16b164ae0a350c5d10e948c1f4ad633f64a61ff79959dd42039d6947fe4fa`).
2. **48 extraction route witnesses** ([tests/balance/routes.json](../tests/balance/routes.json)): One zero-Camera and one all-14-Camera extraction per build (45 using `attempt.gd`, 3 using `alternate.gd` strictly for the 3 zero-baseline Afterimage pairings). These witnesses never enter baseline grid statistics.
3. **Targeted diagnostic probes** (ablation + 10-seed multi-seed alternate study): Controlled experiments run through public `Route.move()` inputs to isolate root causes. Excluded from baseline grid totals.
4. **Human playtest pacing and comprehension**: **NOT_COMPUTABLE** from automated steering bots; requires unaided human sessions under the protocol in Section 7.

---

## 1. Quantitative Breakdown of the 7,200-Attempt Baseline Grid

**OBSERVED** from the complete 7,200-row Standard Normal baseline JSONL (verified byte-identical to [tests/balance/grid.json](../tests/balance/grid.json) via `scripts/balance_report.py`, and spot-verified bit-for-bit on 120 baseline rows against current pack `a97f81f8`):

### 1.1 Policy overview (2,400 attempts per policy)

| Policy | Extracted | Deaths | Win rate | Win median | Win p90 | Win dmg taken (p50 / p90 / max) | Win final HP (p10 / p50 / p90) | Win Sync spent (p50 / p90) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Quiet (0 Cameras) | 2,395 | 5 | 99.79% | 171.1 s (`10,266` t) | 203.2 s (`12,193` t) | 35 / 73 / 118 | 46 / 85 / 101 | 0 / 25 |
| Jobs (3 jobs, 0 Cameras) | 2,385 | 15 | 99.38% | 239.2 s (`14,349` t) | 268.5 s (`16,107` t) | 51 / 92 / 155 | 44 / 83 / 110 | 0 / 31 |
| Blackout (14 Cameras) | 273 | 2,127 | 11.38% | 316.4 s (`18,986` t) | 328.3 s (`19,700` t) | 96 / 116 / 119 | 4 / 24 / 51 | 14 / 61 |

No attempt timed out (`0/7,200`) and no attempt selected an unintended branch or specialization (`wrongBuild = []`). Four Blackout attempts (`cases 1430, 1433, 1436, 1439` — all `arcLoom` on seed `20261231`, dying at tick `7,954` during `pulse` with 6 Camera kills to a `relayWarden`) ended before specialization (`unreachedBuild`).

**Quiet (5 deaths) and Jobs (15 deaths) failures — OBSERVED:**
- **Quiet (5 deaths):** 3 are `arcLoom / closedCircuit` (1 at `moderate` on `20261246`, 2 at `exit` to `sutroSignalWitch` on `20261255` and `20261263`) and 2 are `chorus` (`longWire`, `closedCircuit`) dying at `moderate` to `sutroSignalWitch` on `20261297`.
- **Jobs (15 deaths):** **15/15 (100%) are `arcLoom`** (7 `closedCircuit`, 4 `longWire`, and 1 each of `deadAir`, `shortMemory`, `longFade`, `slipstream` — 6 of the 15 occur on a single seed, `20261262`, where all 6 `arcLoom` specs die to `fogAnalyticsCloud` at Service Gate `exit` or `algorithmicModerate`). Every non-Arc-Loom kit (`civicPulse`, `chorus`, `afterimage`) won `600/600` (100%) in `jobs`.

### 1.2 Blackout survival funnel by loadout (600 attempts each)

| Stage reached | Chorus | Civic Pulse | Arc Loom | Afterimage |
|---|---:|---:|---:|---:|
| Start | 600 (100.0%) | 600 (100.0%) | 600 (100.0%) | 600 (100.0%) |
| Cache cleared | 600 (100.0%) | 600 (100.0%) | 600 (100.0%) | 600 (100.0%) |
| Pulse cleared | 600 (100.0%) | 600 (100.0%) | 596 (99.3%) | 600 (100.0%) |
| Disrupt cleared | 552 (92.0%) | 555 (92.5%) | 491 (81.8%) | 442 (73.7%) |
| Court unlocked (Daemon defeated) | 329 (54.8%) | 331 (55.2%) | 79 (13.2%) | 134 (22.3%) |
| Extraction armed (Moderate defeated) | 290 (48.3%) | 273 (45.5%) | 46 (7.7%) | 87 (14.5%) |
| All 14 Cameras destroyed (Blackout) | 269 (44.8%) | 235 (39.2%) | 42 (7.0%) | 70 (11.7%) |
| **Extracted alive** | **139 (23.2%)** | **100 (16.7%)** | **20 (3.3%)** | **14 (2.3%)** |

Two sharp bottlenecks dominate baseline Blackout:
1. **Grid Junction (`disrupt` + `daemon`):** `1,671 / 2,127` Blackout deaths (**78.6%**) occur at **exact `cameraKills == 10`** (immediately after sweeping the two Grid Junction Cameras and before unlocking Authority Court). Step survival through Daemon drops to `16.1%` for `arcLoom` (`79/491`) and `30.3%` for `afterimage` (`134/442`), versus `59.6%` for both `chorus` and `civicPulse`.
2. **Phoenix Steps extraction hold (`exit`):** Of `616` runs that destroy all 14 Cameras, `343` (**55.7%**) still die during the final 300-tick hold (including `56/70` = `80.0%` of `afterimage` runs that reach 14 Cameras), because `attempt.gd` never evades or strafes while holding the exit pad.

### 1.3 Full 4 × 6 build matrix in Blackout (100 seeds per cell)

| Loadout | Specialization | Branch | Disrupt | Court | Mod def. | 14 Cam | Wins | Warden deaths | Daemon deaths | Sync spent (p50) |
|---|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Chorus | `closedCircuit` | Ricochet Pulse | 92 | 57 | 53 | 47 | **30** | 23 | 19 | 11 |
| Chorus | `deadAir` | Signal Jammer | 93 | 56 | 49 | 46 | **23** | 29 | 17 | 9 |
| Chorus | `shortMemory` | Signal Jammer | 93 | 55 | 48 | 44 | **23** | 28 | 18 | 9 |
| Chorus | `longWire` | Ricochet Pulse | 92 | 50 | 44 | 41 | **23** | 29 | 26 | 10 |
| Chorus | `slipstream` | Ghost Step | 91 | 55 | 51 | 49 | **22** | 27 | 19 | **0** |
| Chorus | `longFade` | Ghost Step | 91 | 56 | 45 | 42 | **18** | 27 | 17 | **0** |
| Civic Pulse | `longFade` | Ghost Step | 92 | 53 | 48 | 42 | **22** | 26 | 23 | 39 |
| Civic Pulse | `closedCircuit` | Ricochet Pulse | 91 | 57 | 51 | 45 | **20** | 28 | 21 | 53 |
| Civic Pulse | `longWire` | Ricochet Pulse | 92 | 57 | 45 | 41 | **17** | 34 | 20 | 47 |
| Civic Pulse | `slipstream` | Ghost Step | 92 | 52 | 44 | 38 | **17** | 25 | 24 | 34 |
| Civic Pulse | `deadAir` | Signal Jammer | 94 | 57 | 44 | 35 | **12** | 34 | 19 | 46 |
| Civic Pulse | `shortMemory` | Signal Jammer | 94 | 55 | 41 | 34 | **12** | 31 | 21 | 43 |
| Arc Loom | `deadAir` | Signal Jammer | 81 | 14 | 8 | 7 | **6** | 25 | 38 | 13 |
| Arc Loom | `shortMemory` | Signal Jammer | 81 | 13 | 8 | 8 | **6** | 25 | 38 | 13 |
| Arc Loom | `longFade` | Ghost Step | 79 | 11 | 10 | 9 | **3** | 34 | 32 | 3 |
| Arc Loom | `longWire` | Ricochet Pulse | 84 | 14 | 7 | 7 | **2** | 36 | 37 | 11 |
| Arc Loom | `slipstream` | Ghost Step | 79 | 9 | 6 | 5 | **2** | 37 | 31 | 3 |
| Arc Loom | `closedCircuit` | Ricochet Pulse | 87 | 18 | 7 | 6 | **1** | 35 | 41 | 11 |
| Afterimage | `closedCircuit` | Ricochet Pulse | 78 | 29 | 23 | 22 | **9** | 36 | 28 | 9 |
| Afterimage | `longFade` | Ghost Step | 72 | 21 | 13 | 10 | **3** | 33 | 31 | **0** |
| Afterimage | `longWire` | Ricochet Pulse | 76 | 24 | 13 | 9 | **2** | 32 | 24 | 9 |
| Afterimage | `deadAir` | Signal Jammer | 72 | 21 | 13 | 9 | **0** | 37 | 25 | 12 |
| Afterimage | `shortMemory` | Signal Jammer | 72 | 18 | 10 | 9 | **0** | 38 | 23 | 12 |
| Afterimage | `slipstream` | Ghost Step | 72 | 21 | 15 | 11 | **0** | 33 | 29 | **0** |

Branch totals across 800 Blackout attempts each: **Ricochet Pulse** `104/800` (`13.00%`, driven by `closedCircuit` `60/400`), **Ghost Step** `87/800` (`10.88%`), **Signal Jammer** `82/800` (`10.25%`).

**Three structural build interactions — OBSERVED & EXPLAINED:**
1. **`deadAir` vs `shortMemory` convergence (`342/400` identical outcomes/ticks/HP/damage in Blackout):** In `1,984/2,400` Blackout runs (`82.7%`), Tamper Spikes (+150 per Camera) push Exposure into **Lockdown** (`>= 900`). Under `game/contact.gd`, numeric Exposure decays toward `recoveryFloor` (`500` after 10 Cameras), but Detection State remains **latched** at `"lockdown"` until Daemon defeat (keeping Director income at 5 tokens/60t), and Daemon defeat resets Exposure directly to `700` (`Hunted`). Consequently, `shortMemory`'s faster recovery (`30t` delay, `4/tick`) cannot unlatch Lockdown, while `deadAir`'s `+60t` suppression (`240t` vs `180t`) exceeds the `120t` Grid Relay requirement already met by base Signal Jammer. Divergences occur only in `58/400` runs where a Fog pulse lands within 36 ticks of a dodge or before Lockdown latches.
2. **`Chorus` vs `Arc Loom` under `closedCircuit`:** Under `game/arsenal.gd` (matching `specs/tuning-and-encounters.md`, *"Reserve continuation before echoes"*), `closedCircuit` reserves the nearest aware secondary target for a `5`-damage `ricochetPulse` bounce and erases it from the echo/chain list. For **Chorus**, erasing the sole secondary target triggers its solo primary fold (`8 + 4 = 12` primary + `5` bounce = `17` damage vs `12` without `closedCircuit`), producing the #1 Blackout build (`30/100`). For **Arc Loom**, erasing the nearest secondary target replaces a `3`-damage **60-tick Disrupted** chain hit (which cancels enemy attacks and halts movement) with a non-disrupting `5`-damage bounce — contributing to `arcLoom / closedCircuit` having the lowest Blackout win rate (`1/100`), `3/5` Quiet deaths, and `7/15` Jobs deaths.
3. **Weapon base single-target DPS and reach gap:** Under `contracts/gameplay-v3.json`, `chorus` delivers `12` dmg/24t (`30.0` DPS solo, `16` dmg/24t on Sync, `11 m` reach), `civicPulse` delivers `11.67` avg dmg/24t (`29.2` DPS + effortless Focus Sync `34`–`53` times/run, `12 m` reach), `afterimage` delivers `10` dmg/26t (`23.1` DPS without Prime/Sync, `12 m` reach), and `arcLoom` delivers `7` dmg/24t (`17.5` DPS single-target, **`8 m` reach** — unable to contest distant Wardens/artillery without closing).

### 1.4 Blackout stage × fatal source cross-tabulation (2,127 deaths)

| Active objective target | Total deaths | Daemon | Relay Warden | Witch | Correlator | Moderate | Vendor | Fog Cloud | Informant | Drone |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `daemon` | **1,159** (54.5%) | 621 | 384 | 29 | 14 | 0 | 49 | 47 | 11 | 4 |
| `exit` | **326** (15.3%) | 0 | 120 | 118 | 11 | 0 | 33 | 30 | 0 | 14 |
| `disrupt` | **286** (13.4%) | 0 | 169 | 16 | 48 | 0 | 23 | 12 | 5 | 13 |
| `moderate` | **177** (8.3%) | 0 | 13 | 1 | 2 | 137 | 12 | 7 | 3 | 2 |
| `destroy` | **96** (4.5%) | 0 | 28 | 0 | 35 | 0 | 12 | 8 | 13 | 0 |
| `walk` | **79** (3.7%) | 0 | 24 | 4 | 34 | 0 | 3 | 7 | 6 | 1 |
| `pulse` | **4** (0.2%) | 0 | 4 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| **Total** | **2,127** | **621** | **742** | **168** | **144** | **137** | **132** | **111** | **38** | **34** |

Note that `relayWarden` is the single largest fatal source (`742`, 34.9% of all Blackout deaths), killing `169/286` (`59.1%`) at `disrupt` and `384/1,159` (`33.1%`) during `daemon`. Because Relay Wardens anchor within 2 m of a live sector Relay (`game/director.gd`), hold a `16 m` attack reach (`game/roles.gd`, reaching the Daemon pad 10 m away), and refresh `Guarded` (180t, absorbing 1 hit) on every attack warning, any pre-Daemon Lockdown dwell on Grid Junction stacks Wardens directly over the `disrupt` and `daemon` fight.

### 1.5 Resource / HP budget and seed variance

- **Vitality dependency (OBSERVED):** Baseline Blackout takes zero optional jobs (`0` heals). Every run starts at `100 HP` and can gain at most `+20 HP` from `vitality`. All `273/273` (`100%`) Blackout wins had `vitality` (and `0/634` runs without `vitality` survived to Court). Among the `273` wins, **`124/273` (`45.4%`) took `>= 100` damage** (strictly requiring Vitality's +20 HP to survive), and `70/273` (`25.6%`) finished with `<= 10 HP` (`43` with `1`–`5 HP`).
- **Perk offer pool (OBSERVED):** Once `disrupt` finishes, `contracts.core == "done"`, so `breachGuard` and `tacticalReserve` are excluded from milestone offers (`future_core == false` in `game/encounter.gd`), leaving 4 eligible perks (`vitality`, `quickRecovery`, `fieldDiscipline`, `kineticCadence`). Because milestone 1 draws 3 of 4 (`79/100` seeds offer `vitality` immediately after `disrupt`) and milestone 2 draws the remaining 3, any run surviving Daemon is guaranteed `vitality` by Court; `breachGuard` and `tacticalReserve` are only reachable through optional jobs completed before `disrupt`.
- **Seed variance (`0` to `14` wins/seed, median `2`, p90 `8`):**
  - `36` seeds had `0/24` Blackout wins (`864` runs: `76.0%` reached `disrupt`, `19.6%` unlocked Court, `46.4%` of deaths caused by `relayWarden`, `62.6%` had Vitality at milestone 1).
  - `53` seeds had `1`–`7` wins (`1,272` runs: `12.66%` win rate, `28.5%` Warden death share).
  - `11` seeds had `>= 8` wins (`264` runs: `42.42%` win rate, `97.0%` reached `disrupt`, `64.0%` unlocked Court, only `15.8%` Warden death share, `79.5%` Vitality at milestone 1). Top seeds: `20261310` (14), `20261212` (13), `20261238` (12), `20261263` (11), `20261285` (11).
  - **INFERRED:** Because `director.gd` shares one seeded RNG stream across all district reinforcement draws, seeds that roll `relayWarden` during pre-Daemon Grid Junction Lockdown snowballs Warden stacking on the Grid Relay (e.g., seed `20261216` had `22/24` Warden deaths).

---

## 2. Daemon Relay Deadline Feasibility (`relay_probe.gd`)

**OBSERVED** across all 12 probe cases (seeds `20261212`–`20261214` × 4 loadouts, `signalJammer / deadAir / blackout`) re-verified on current build `a97f81f8` across **4 targets** (Linux source, Linux `Linux.pck`, Linux `Windows.pck`, and **native Windows** `Godot_v4.7.2-stable_win64_console.exe` + `Windows.pck` — **48/48 executions, 0 mismatches**):

- **Active Daemon warning ticks:** `4,626`
- **Relay-open ticks:** `1,454` across `34` openings (`23` completed interrupts)
- **Too late to start a fresh 30-tick hold (`remaining < 30`):** `427` ticks (`137` salvaged by accrued hold progress)
- **Too late to finish even with accrued hold (`remaining + hold < 30`):** **`290` ticks (`19.9%` of open ticks)** — `91` while within 2 m of the relay, `276` inside the forecast ring, and `209` overlapping another unspent warning on the same surface.
- Confirmed narrow-definition damage-induced hold resets: `0`.

The presentation fix documented in [docs/grid-daemon.md](grid-daemon.md#interrupt-timing-and-escape) retires the relay marker once a hold can no longer finish and switches guidance toward the safe ring edge. Whether unaided humans recognize the transition from "hold relay" to "exit ring" under overlapping alerts remains an open playtest question (Section 7).

---

## 3. Root-Cause Diagnosis: Afterimage & Arc Loom Baseline vs Alternate

### 3.1 2 × 2 × 2 factorial ablation on seed `20261212` (64 runs)

Between [attempt.gd](../tests/balance/attempt.gd) and [alternate.gd](../tests/balance/alternate.gd), exactly three driver decisions change:
- **`J` (Optional jobs + heal):** Complete `token`, `rescue`, and `restore` before Grid Junction and select `heal` (`+20 HP`) whenever `hp + 20 <= maxHp` (up to `+60 HP` recovery).
- **`D` (Grid ordering — Daemon before Grid Cameras):** Complete `disrupt` → `daemon` first, then sweep the two Grid Cameras afterward (avoiding pre-Daemon Lockdown and pre-Daemon Grid Camera dwell).
- **`E` (Evade during `destroy` and `disrupt`):** Call `evade()` while destroying Cameras and suppressing the Grid Relay (baseline `attempt.gd` stands motionless during both actions).

A faithful diagnostic probe (verified bit-for-bit against both `attempt.gd` and `alternate.gd` `eventDigest`/`stateDigest`) tested all 8 `J × D × E` combinations across 8 builds (64 runs, plus 15 surface-bucketed telemetry runs):

| Build (seed `20261212` Blackout) | `---` (Base) | `J--` | `-D-` | `--E` | `JD-` | `J-E` | `-DE` | `JDE` (Alt) |
|---|---|---|---|---|---|---|---|---|
| `afterimage / deadAir` | Death (`0`, Daemon) | Death (`0`, Daemon) | Death (`0`, Mod) | **Win (`33 HP`)** | Death (`0`, Daemon) | **Win (`2 HP`)** | **Win (`27 HP`)** | **Win (`10 HP`)** |
| `afterimage / shortMemory` | Death (`0`, Daemon) | Death (`0`, Daemon) | Death (`0`, Mod) | **Win (`33 HP`)** | Death (`0`, Daemon) | **Win (`2 HP`)** | **Win (`27 HP`)** | **Win (`10 HP`)** |
| `afterimage / slipstream` | Death (`0`, 12 Cam) | Death (`0`, Exit) | Death (`0`, Daemon) | Death (`0`, 12 Cam) | Death (`0`, Exit) | Death (`0`, Daemon) | Death (`0`, Exit) | **Win (`19 HP`)** |
| `afterimage / closedCircuit` | **Win (`6 HP`)** | Death (`0`, 12 Cam) | Death (`0`, 8 Cam) | Death (`0`, 12 Cam) | **Win (`16 HP`)** | Death (`0`, Exit) | **Win (`2 HP`)** | **Win (`1 HP`)** |
| `arcLoom / deadAir` | Death (`0`, Daemon) | Death (`0`, Exit) | Death (`0`, Daemon) | Death (`0`, Daemon) | Death (`0`, Exit) | Death (`0`, Exit) | Death (`0`, Daemon) | **Win (`29 HP`)** |
| `arcLoom / closedCircuit` | Death (`0`, Daemon) | Death (`0`, Mod) | Death (`0`, Daemon) | Death (`0`, Daemon) | Death (`0`, Walk) | Death (`0`, Daemon) | Death (`0`, Mod) | **Win (`34 HP`)** |
| `chorus / deadAir` | **Win (`1 HP`)** | **Win (`13 HP`)** | **Win (`41 HP`)** | **Win (`33 HP`)** | Death (`0`, Walk) | **Win (`10 HP`)** | **Win (`3 HP`)** | **Win (`30 HP`)** |
| `civicPulse / deadAir` | **Win (`10 HP`)** | Death (`0`, Exit) | **Win (`11 HP`)** | **Win (`16 HP`)** | **Win (`4 HP`)** | **Win (`11 HP`)** | **Win (`29 HP`)** | **Win (`14 HP`)** |
| **Wins (3 zero-base Afterimage)** | **0/3** | 0/3 | 0/3 | **2/3** | 0/3 | **2/3** | **2/3** | **3/3** |
| **Wins (all 8 builds)** | **3/8** | 1/8 | 2/8 | **4/8** | 2/8 | **4/8** | **5/8** | **8/8** |

**Exact surface-bucketed stage damage (OBSERVED on seed `20261212`):**
- **`afterimage / deadAir` and `shortMemory` (identical traces):**
  - Baseline (`---`): took `9` (Residential) + `14` (Service) + **`29` (Grid Cameras, un-dodged)** + `10` (Grid Disrupt, un-dodged) = `62` dmg before Daemon, entering Daemon at `58/120 HP` (after Vitality) and dying to `58` Daemon-stage damage.
  - **`--E` alone** (no jobs, no healing, baseline Grid order): eliminated Service (`14 -> 0`) and Grid Camera (`29 -> 0`) damage completely, entered Daemon at **`91/120 HP`** (+33 HP swing) while also increasing Afterimage `primeSpent` from `14 -> 31`, and **extracted with `33/120 HP`** (`87` total damage taken). Every config with `E` won (`4/4`); every config without `E` died (`0/4`).
  - Full `JDE`: entered Daemon at **`120/120 HP`** (+62 HP over baseline), zero Grid Camera / Disrupt damage, extracted with `10/120 HP`.
- **`afterimage / slipstream`:**
  - Baseline (`---`): took `49` pre-Grid dmg (`21` Residential, `10` Service, `18` Civic) + `10` Disrupt -> entered Daemon at `61 HP`, reached Court at `19 HP`, died at `12` Cameras (`5 HP`).
  - `-DE` reached Phoenix Exit with `14` Cameras at `28 HP` and died on the un-dodged exit pad; `JDE` added 3 optional heals (`+60 HP`), entering Daemon at **`109/120 HP`** and Phoenix Exit at `51 HP`, extracting with `19/120 HP`.
- **`arcLoom / deadAir` & `closedCircuit`:**
  - Baseline (`---`): Arc Loom's `8 m` reach + un-dodged camera work caused `66` (`deadAir`) and `52` (`closedCircuit`) pre-Grid damage, leaving only `34 HP` and `48 HP` entering Daemon.
  - Only the combined `JDE` strategy (recovery before Grid + Daemon before Grid Cameras + dodging during work) raised Daemon-entry HP to `86 HP` / `116 HP` and cut Daemon damage to `25` / `24`, extracting with `29 HP` and `34 HP`.

### 3.2 Multi-seed alternate validation across 10 seeds (`20261212`–`20261221`, 240 runs)

**OBSERVED** (strictly separate from the 7,200 baseline grid). Notably, 7 of these 10 seeds (`20261213`–`20261217`, `20261220`, `20261221`) had **0/24 baseline Blackout wins across all kits**. All `120/120` baseline rows reproduced the historical `bd22c8a` grid `eventDigest` and `stateDigest` bit-for-bit.

| Loadout | Specialization | Baseline wins (10 seeds) | Alternate wins (10 seeds) | Baseline Court unlocked | Alternate Court unlocked | Alt. Sync p50 | Alt. Prime p50 |
|---|---|---:|---:|---:|---:|---:|---:|
| Afterimage | `deadAir` | 0/10 | **2/10** (`1212`, `1217`) | 2/10 | **9/10** | 16 | 29 |
| Afterimage | `shortMemory` | 0/10 | **2/10** (`1212`, `1217`) | 2/10 | **9/10** | 16 | 29 |
| Afterimage | `longWire` | 1/10 | **2/10** | 1/10 | **8/10** | 13 | 28 |
| Afterimage | `closedCircuit` | 1/10 | **7/10** | 3/10 | **8/10** | 13 | 27 |
| Afterimage | `longFade` | 0/10 | **3/10** | 3/10 | **9/10** | **0** | 29 |
| Afterimage | `slipstream` | 0/10 | **3/10** (`1212`, `1214`, `1217`) | 3/10 | **9/10** | **1** | 31 |
| **Afterimage total** | **All 6 specs** | **2/60 (3.3%)** | **19/60 (31.7%)** | **14/60 (23.3%)** | **52/60 (86.7%)** | — | — |
| Arc Loom | `deadAir` | 0/10 | **4/10** | 1/10 | **7/10** | 17 | 0 |
| Arc Loom | `shortMemory` | 0/10 | **4/10** | 0/10 | **6/10** | 16 | 0 |
| Arc Loom | `longWire` | 0/10 | **2/10** | 1/10 | **5/10** | 12 | 0 |
| Arc Loom | `closedCircuit` | 0/10 | **3/10** | 2/10 | **8/10** | 15 | 0 |
| Arc Loom | `longFade` | 1/10 | **3/10** | 2/10 | **7/10** | 3 | 0 |
| Arc Loom | `slipstream` | 1/10 | **0/10** | 1/10 | **7/10** | 1 | 0 |
| **Arc Loom total** | **All 6 specs** | **2/60 (3.3%)** | **16/60 (26.7%)** | **7/60 (11.7%)** | **40/60 (66.7%)** | — | — |

**Key multi-seed findings:**
1. All three zero-baseline Afterimage pairings (`deadAir`, `shortMemory`, `slipstream`) win across **multiple seeds** under `alternate.gd`, including on seeds where the baseline won `0/24` across all kits (`20261214`, `20261217`).
2. Across the seven 0/24 baseline seeds, Afterimage + Arc Loom jumped from `0/84` (`0.0%`) to **`25/84` (`29.8%`)** wins (succeeding on 6 of 7 zero-baseline seeds).
3. `disrupt` deaths vanished (`14 -> 0` for Afterimage; `6 -> 0` for Arc Loom), and `daemon` deaths dropped from `30 -> 6` (Afterimage) and `45 -> 17` (Arc Loom). The #1 remaining alternate death point is `exit` (`17/41` Afterimage deaths, `13/44` Arc Loom deaths) because neither `attempt.gd` nor `alternate.gd` dodges or strafes inside the Phoenix Steps extraction pad.

### 3.3 The Evasion-Sync economy gap (OBSERVED across 240 runs)

Across all **240 multi-seed runs** (and `64` ablation runs):
- Total non-projectile attacks evaded during dodge i-frames (`evadedNonProj`): **`2,884`**
- Total projectile attacks evaded during dodge i-frames (`evadedProj`): **`1`** (`0.035%`)
- Total Sync grants across 60 Afterimage alternate runs: `signalJammer: 397`, `ricochetPulse: 252`, `contactBreak: 24`, **`evasion: 0`**, **`ghostStep: 0`**.

**Cause (OBSERVED in `game/roles.gd`, `game/arsenal.gd`, `game/contact.gd`):** Only 2 of 9 hostile actors (`sutroSignalWitch`, `interceptorDrone`) fire `projectile = true` line attacks (`radius = 0.25 m`). All other 5 regular enemies (`relayWarden`, `victorianVendor`, `fogAnalyticsCloud`, `cableCarCorrelator`, `autonomousInformant`) and both bosses (`improperSearchDaemon`, `algorithmicModerate`) set `projectile = false`. Moreover, dodging *perpendicularly out* of a `0.25 m` Witch/Drone line causes `roles.gd` to emit `"miss"` rather than `"evaded"`; `"evaded"` fires only if the courier stays inside the `0.25 m` beam corridor during the 10-tick i-frame window. Because Blackout destroys Cameras (removing `contactBreak` and clean-crossing Sync sources), `afterimage + ghostStep` receives almost **zero Sync** across an entire Blackout run (`median 0`–`1`), even while dodging 30+ times.

---

## 4. A06–A10 Cross-OS Verification Matrix (Build `a97f81f8` / `cb13300`)

**OBSERVED** on staged build `a97f81f8dc711d4e61682e8fb1c33f6e9efff035d74427a7d1c60abe3056c080` (`Windows.pck` SHA-256 == `Linux.pck` SHA-256), using pinned Godot `4.7.2.stable.official.ed1daf0bf` on **Linux x86_64** (`game/`, `Linux.pck`, `Windows.pck`) and **native Windows x64** (`Godot_v4.7.2-stable_win64_console.exe` + `Windows.pck`), each with isolated fresh profiles:

| Verification suite | Gates | Checks | Targets | Executions | Result | Parity mismatches |
|---|---|---:|---|---:|---|---:|
| 48 extraction routes (`routes.py` + native Win) | A06, A07, A10, A12 | 48 | Linux src, Linux.pck, Win.pck (Linux), **Native Win + Win.pck** | **192** | **PASS** (all 24 builds × 0 & 14 Cameras) | **0** |
| Builds, choices, perks, arsenal, awards | A06 | 11 | Linux src, Linux.pck, Win.pck (Linux), **Native Win + Win.pck** | **44** | **PASS** | **0** |
| Network disruption, alerts, nodes, blackout | A07 | 6 | Linux src, Linux.pck, Win.pck (Linux), **Native Win + Win.pck** | **24** | **PASS** | **0** |
| Director, roles, patrol, pacing | A08 | 4 | Linux src, Linux.pck, Win.pck (Linux), **Native Win + Win.pck** | **16** | **PASS** | **0** |
| Contracts, Daemon, Moderate (all 4 kits, ties) | A09 | 21 | Linux src, Linux.pck, Win.pck (Linux), **Native Win + Win.pck** | **84** | **PASS** | **0** |
| Extraction (all 3 exits, blackout, jobs, ties) | A10 | 10 | Linux src, Linux.pck, Win.pck (Linux), **Native Win + Win.pck** | **40** | **PASS** | **0** |
| Daemon relay deadline probe (`relay_probe.gd`) | A08, A09 | 12 | Linux src, Linux.pck, Win.pck (Linux), **Native Win + Win.pck** | **48** | **PASS** (`4,626` warn / `1,454` open / `290` late / `23` int) | **0** |
| Mode finishes (`quick`, `standard`, `daily`) | A01, A06, A13 | 3 | Linux src, **Native Win + Win.pck** | **6** | **PASS** | **0** |
| Balance & repo Python unit tests | A06–A10 | 45 | Python 3 (Linux) | **45** | **PASS** (1 Windows-host-only test skipped) | **0** |

**Exact invariants confirmed across Linux and native Windows:**
- **A06 (Builds & rewards):** All 24 weapon × branch/specialization pairings extract with 0 Cameras and with all 14 Cameras; no duplicate perks, no invalid offers, `breachGuard`/`tacticalReserve` withheld after final core contract, unique Sync consumption, Arc Loom locked on fresh profile and unlocked only after verified Standard win (available in practice), Daily neutrality preserved (`choices`, `branchsense`, `ricochet`, `checkpoints/*`, `arsenal/vectors`, `archive/awards`).
- **A07 (Network disruption):** Suppression vs destruction, persistent integrity damage, single `+150` Tamper Spike, relay cut/drop/dedup, zero and all 14 Cameras viable, Blackout optional (`alerts`, `nodes`, `network/*`).
- **A08 (Director & fairness):** Global (`160`) and sector (`40`) caps, token budget cap (`120`), seeded role coordination and lost-contact expiry (`300t` -> `180t` -> patrol), spawn clearance (`>= 8 m`), respite (`120t`) (`director`, `roles`, `patrol`, `pacing`).
- **A09 (Objectives & bosses):** Required graph enforced; optional failure never locks final path (`tests/contracts/*`, `tests/daemon/optional.gd` across all 4 kits); no skipped phases on simultaneous HP threshold crossing (`tests/daemon/model.gd`, `tests/moderate/model.gd`), policy announcements 60t before 360t terms, all 4 kits defeat Moderate (`tests/moderate/kits.gd`), death-before-victory terminal precedence (`tests/daemon/ties.gd`, `tests/moderate/ties.gd`).
- **A10 (Extraction):** All 3 exits (`phoenixSteps` 300t, `serviceGate` 360t, `transitExit` 420t) verified end-to-end; reset on exit/switch, finite announced pressure, simultaneous death outranks extraction with single `studyEnded` (`tests/extraction/*`).

---

## 5. Scripted Pacing vs Target Duration (Why Bots Cannot Close Pacing)

**OBSERVED** scripted simulation durations (60 Hz ticks, zero menu/reading delay):

| Mode / Policy | Scripted duration | Target human median (`contracts/gameplay-v3.json`) | Ratio (target / bot) |
|---|---:|---:|---:|
| Quick Assist (`tests/modes/finish.gd`) | `9,339` t (**2.59 min**) | 5–8 min (`18,000`–`28,800` t) | 1.9×–3.1× |
| Standard Quiet Normal (baseline median) | `10,266` t (**2.85 min**) | 12–18 min (`43,200`–`64,800` t) | 4.2×–6.3× |
| Standard All-Jobs (`finish.gd` Assist / grid Normal median) | `11,993`–`14,349` t (**3.33–3.99 min**) | 12–18 min | 3.0×–5.4× |
| Daily Normal (`tests/modes/finish.gd`) | `13,164` t (**3.66 min**) | 12–18 min | 3.3×–4.9× |
| Standard Blackout Normal (baseline / alternate median) | `18,986`–`22,448` t (**5.27–6.24 min**) | 12–18 min | 1.9×–3.4× |

**NOT_COMPUTABLE:** Real human run duration, pause/choice time, route-discovery overhead, and combat kiting time cannot be inferred from deterministic straight-line steering drivers. Even so, a 3–4× gap between scripted Standard (`~3–4 min`) and target (`12–18 min`) is a high-priority measurement target for human playtesting.

---

## 6. Fairness & Readability Audit Verdict (`game/*`)

**OBSERVED:** Direct code audit of all gameplay kernel scripts against `specs/mechanics.md`, `specs/tuning-and-encounters.md`, and `contracts/gameplay-v3.json` found **zero ruleset violations, zero soft-locks, zero skipped boss phases, and zero terminal tie-precedence bugs** in `uss-rules-001`.

Per repository policy (`AGENTS.md` and `specs/tuning-and-encounters.md`), **no gameplay rules or numeric tuning in `game/*` or `contracts/gameplay-v3.json` were mutated from bot outcomes alone.** Instead, five **PROPOSED** post-playtest evaluation candidates (for a future versioned ruleset `uss-rules-002`, only if confirmed by human trials) are logged with quantitative motivation:

1. **Afterimage / Ghost Step evasion Sync trigger (`evadedProj = 1` vs `evadedNonProj = 2,884`):** Evaluate whether players expect dodging cleanly out of Witch/Drone lines or i-framing area/boss warnings to grant Sync, and whether `afterimage + ghostStep` feels Sync-starved in high-disruption play.
2. **Lockdown latch readability & `shortMemory` value under Blackout:** Evaluate whether players understand why numeric Exposure drops to `500` while Detection State stays latched at `LOCKDOWN` (and whether `deadAir` vs `shortMemory` feel meaningfully distinct once Lockdown triggers).
3. **`Arc Loom + Closed Circuit` disruption trade-off:** Evaluate whether players notice or dislike that `closedCircuit` replaces the nearest 60-tick Disrupted chain with a non-disrupting `5`-damage bounce (and whether `arcLoom`'s `8 m` range feels fair vs `16 m` Wardens/artillery).
4. **Grid Junction Relay Warden stacking & Blackout routing:** Evaluate whether players naturally discover doing optional jobs for recovery and defeating Daemon before sweeping Grid Cameras, or whether early Lockdown causes unfair-feeling Warden walls at `disrupt`/`daemon`.
5. **Mode length calibration:** Measure real Quick and Standard completion times before deciding whether to adjust encounter wave count, map traversal, or boss HP (or amend the 12–18 min Standard target).

---

## 7. Unaided Human Playtest Protocol (A08, A20, Issue #30)

This protocol produces genuine, non-fabricated human evidence for the open balance, pacing, and comprehension gates. **Automated drivers never substitute for these sessions.**

### 7.1 Cohort, environment, and blindness rules
- **Participants:** `>= 5` independent players (consistent with A20), not project authors, with recorded consent and anonymized IDs (`P01`–`P05+`). Include at least 2 players on keyboard+mouse and at least 2 on a physical controller.
- **Build & hardware:** Native Windows x64 release build from a single pinned SHA (record exact pack SHA-256, OS, GPU, resolution, preset, text scale, and fresh isolated profile per participant).
- **Zero external coaching:** Provide no verbal hints, control diagrams beyond in-game UI, or strategy advice during play. Intervene only on a crash or hard lock, and record any intervention as a gate failure for that task.

### 7.2 Session sequence (~45–60 min per participant)
1. **Task 1 — Field Training & Quick Run (`5–8 min` target):** Start from title on a fresh profile. Complete Field Training, start **Quick (Normal)** with any starter kit (`Civic Pulse`, `Chorus`, or `Afterimage`), play to extraction or death, and retry once if defeated.
2. **Task 2 — Standard Run (`12–18 min` target, unaided routing):** Start **Standard (Normal)** on fixed comparison seed `20261212` (so receipts are directly comparable across participants while preserving unaided routing). Do not tell the player whether to destroy Cameras or accept optional jobs.
3. **Task 3 — High-Disruption / Grid Junction Focus Run:** Ask the participant to attempt a second Standard run (seed `20261214` or `20261217`) where they actively destroy Cameras along the way (testing Blackout discovery, Exposure floor, Lockdown latch, and Grid Junction order) using a different loadout (assign `Afterimage` to at least 2 players and `Arc Loom` in practice/post-unlock to at least 2 players).
4. **Post-session structured interview (5–10 min, recorded verbatim without leading prompts):** Ask the participant to explain in their own words before revealing any mechanics.

### 7.3 Telemetry & observation capture sheet (per run)
Record from the private run receipt (kept outside Git) + observer stopwatch:
- **Pacing:** Total wall-clock time, active simulation ticks (`ticks / 60`), time spent in choice screens, time spent paused, and per-district split times (`cache`, `pulse`, `disrupt`, `daemon`, `moderate`, `exit`).
- **Choices & build:** Loadout, branch, specialization, perks chosen, optional jobs accepted/completed/declined/failed, heal vs perk picks, and whether the player understood perk descriptions without hesitation.
- **Disruption & Grid Junction:** Cameras suppressed vs destroyed, Exposure floor reached, whether/when Lockdown latched, order of Grid Cameras vs `disrupt` vs `daemon`, death stage, and attributed fatal source.
- **Daemon relay deadline:** Count of attempted relay holds, late holds aborted after marker retirement, successful interrupts, and hits taken inside the ring.

### 7.4 Decision thresholds & comprehension rubric

| Open question | Observation / interview prompt | Pass / no-tune signal | Trigger for versioned tuning (`uss-rules-002`) or UX fix |
|---|---|---|---|
| **A20 core comprehension** | "Explain how detection/Exposure works, why you lost (or nearly lost), and how extraction works." | `>= 4/5` explain all three accurately without coaching. | `< 4/5` -> UX/tutorial clarity fix before tuning numbers. |
| **Quick & Standard pacing** | Median wall-clock & sim time across unaided completions. | Quick median in `5–8 min`; Standard median in `12–18 min` (or players report pacing feels complete). | Standard unaided median `< 9 min` or `> 22 min` -> inspect whether encounter count/length or target spec needs versioned revision. |
| **Exposure floor & Lockdown latch** | "What changed permanently when you destroyed Cameras? Why did Lockdown stay active when the bar dropped?" | `>= 4/5` recognize permanent floor and Lockdown latch before Court. | Players misread `500` Exposure under Lockdown as safe -> HUD latch cue fix before tuning Lockdown thresholds. |
| **Blackout discovery & recovery** | Did players organically use optional jobs for healing or delay Grid Cameras until after Daemon after a Grid death? | Players identify a recoverable counter-strategy within 2 attempts and report Blackout feels high-risk/fair. | Players feel trapped at Grid Junction even with jobs/evasion, or `Afterimage`/`Arc Loom` feel strictly weaker/starved of Sync -> open versioned tuning ticket citing matched human + grid evidence. |
| **Daemon relay deadline** | "When the relay icon vanished mid-attack, what did you think happened and what did you do?" | `>= 4/5` read marker retirement as "too late—exit ring" rather than a bug. | Players keep trying to hold the retired relay or confuse ring safe center -> refine audio/visual cutoff telegraph. |

---

## 8. Reproduction Commands

Run from the repository root with `RECORD` pointing to a staged encounter directory containing `game/`, `Linux.pck`, and `Windows.pck`:

```sh
# 1. Fast balance unit tests & strict grid/routes separation check
python3 -B tests/balance/check.py -v
python3 -B tests/balance/test_report.py -v
python3 -B tests/balance/test_routes.py -v

# 2. Verify all 48 extraction routes across source, Windows.pck and Linux.pck
python3 -B tests/balance/routes.py "$RECORD" --workers 6

# 3. Verify Daemon relay deadline probe (12 cases; swap --path for --main-pack on packs)
for seed in 20261212 20261213 20261214; do
  for kit in civicPulse chorus afterimage arcLoom; do
    profile=$(mktemp -d)
    HOME="$profile" XDG_DATA_HOME="$profile" XDG_CACHE_HOME="$profile" XDG_CONFIG_HOME="$profile" \
      godot --headless --path "$RECORD/game" --script "$PWD/tests/balance/relay_probe.gd" \
        -- "$seed" "$kit" signalJammer deadAir blackout || exit 1
  done
done
```
