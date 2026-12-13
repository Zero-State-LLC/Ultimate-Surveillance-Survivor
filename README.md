# Ultimate Surveillance Survivor

**Specification baseline:** 0.1.0 | **Status:** implementation candidate, no runtime or benchmark certified | **Source:** [Public development repository](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor)

Ultimate is a standalone evolution of Surveillance Survivor: Signal & Noise. Retain the deterministic daily-run identity and surveillance-as-threat thesis; rebuild presentation in real-time 3D and deepen every gameplay system. The goal is an exceptional, legible, replayable survival-action game, not a city simulator with incidental combat.

The repository became public on 12 December 2026. Keep historical source checkouts, comparison packs, unapproved art and private logs outside this repository. Playtesting and release approval remain separate.

## Start here

1. Read [AGENTS.md](AGENTS.md), [constitution](specs/constitution.md), [intent](specs/intent.md), [product spec](specs/product.md) and [GLOSSARY.md](GLOSSARY.md).
2. Read [mechanics](specs/mechanics.md), [architecture](specs/architecture.md), [interfaces](contracts/interfaces.md), [acceptance](specs/acceptance.md) and [source audit](docs/source-audit.md).
3. Work the [Wayfinder map](wayfinder/MAP.md). Research tickets close only with evidence. The user has delegated design decisions; no fabricated human reviews.
4. Use the canonical [task graph](plan.json), individual [implementation tickets](.scratch/ultimate/issues/), and [agent runbook](docs/agents/runbook.md). The local ticket tree is the bootstrap tracker; once published, GitHub Issues is the operational tracker and `plan.json` remains the initial dependency manifest.
5. Validate the baseline with `python3 scripts/validate_plan.py`. Its initial work list is historical. Use the [live issue graph](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/issues/2) to select work.

## Continue development

See [handoff.md](handoff.md) for the playable build, verification commands, current blockers and prioritized backlog.

Use the [Linux and Windows resume guide](docs/agents/resume.md) and [Codex instructions](CODEX-HANDOFF.md). From a clean checkout on `integration/ultimate`, run `python3 scripts/resume.py --directory .` to verify live dependencies and launch Codex. Add `--check-only` for a read-only check. Publication is complete. Leave the [original bootstrap](docs/bootstrap.md) archived.

## Developer builds

**[Countermeasure Workshop](docs/workshop.md)** lets you earn a countermeasure, specialize and select two perks. Press P, Tab and Enter, or launch with `-- --workshop`.

[Spatial cues and accessibility controls](docs/cue-review.md) are available in the encounter build.

[District Contracts](docs/district-contracts.md) adds three core objectives, three timed side jobs and fights against the [Grid Daemon](docs/grid-daemon.md) and [Algorithmic Moderate](docs/authority-court.md). Choose an [extraction route](docs/extraction.md) and hold it against announced arrivals. Start with `-- --contracts`. Try Chorus on Assist for the review route. [Pause controls](docs/cue-review.md) include enlarged text, reduced effects and an adaptive music mixer.

**[Squad practice](docs/squad-practice.md)** adds four selectable loadouts, three difficulties and seven enemy roles. In Civic Pulse press P or click the right stick.

**[Play Civic Pulse](docs/residential-trace.md)** to try the isolated Residential trace. Take a signal from a Camera field, survive two Vendors and get home Hidden. Press N before moving to practice disruption across the seven district labs.

**[Play Civic Relay](docs/civic-relay.md)** to try the current movement model on five connected districts. This opt-in engineering course has a separate profile, original sound cues and no historical game dependency. Hold the district expansion gate for human review.

| Component | What works | What still needs evidence |
| --- | --- | --- |
| [Historical reference and title](docs/u01-oracle-and-shell.md) | Reproduce 117 historical records and run the isolated Ultimate title | New rules and end-to-end gameplay |
| [Residential Wedge](docs/u02-run.md) | Play one legacy seed on a 3D street using the private reference pack | Human review, physical controls and sustained timing |
| [Seeded city compiler](docs/u03-recipe.md) | Compile and validate seven connected districts in three modes | Full gameplay integration |
| [Movement](docs/u04-movement.md) | Sweep, slide and dodge across ramps, tested on 100 seeds per mode | Physical controller and combat integration |
| [District views](docs/u15-districts.md) | Stream seven isolated studies and follow a courier through five | Independent visual scoring, sustained loads and expansion decision |
| [Platform assessment](docs/u23-platforms.md) | Windows and Linux headless launch, unsigned macOS cross-export | Native graphical and mobile qualification |

The title, comparison and relay are separate executables. The gameplay overhaul is in progress.

## Scope in one sentence

A complete offline desktop-first, controller-friendly top-down 3D run through a fictionalized seven-district San Francisco, featuring a living surveillance network, escalating enforcement, branching builds and objectives, multiple viable extraction paths, seeded daily and standard runs, and a measurable quality/performance floor. Mobile is a separate feasibility and admission track.

## Status and evidence

All new gameplay values are design baselines, not balance or performance observations. The historical game pack stays outside the repository. Do not describe the product as production-ready until all release gates are evidenced. Keep SS-godot 2.0, SS-runtime and SS-specs untouched; Ultimate gets its own version and storage namespace.
