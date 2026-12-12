# Product specification: Ultimate 0.1

## Problem statement

Players should experience a living urban surveillance system in which they can choose routes, manipulate local threats, build distinctive combat strategies and survive escalating enforcement. A visually ambitious city must enhance tactical readability, not conceal the action.

## Solution

An offline top-down 3D survival-action game in the Civic Seam. The initial release includes one complete fictionalized city region with seven districts, authored topology plus validated seeded variation, a compact 5–8 minute Quick operation, a 12–18 minute Standard operation, and a deterministic Daily operation derived from UTC date. All use the same authority and encounter framework, not separate implementations. Target desktop Windows x64 first; controller and keyboard are first-class. Assess macOS/Linux and iPhone native support separately. No forced online accounts, loot boxes, ads or telemetry.

## Player journey and workflows

| Journey | Workflow | Observable acceptance |
|---|---|---|
| First launch | Settings/accessibility → tutorial practice → choose loadout → start | A01, A02 |
| Survey | Read map, coverage, Camera fields and optional objectives → choose a route | A03, A04 |
| Fight | Move/dodge → acquire targets → use Sync and countermeasures → collect rewards | A05, A06 |
| Disrupt | Encounter network coverage → suppress, disable or destroy a node → observe changes and risks | A03, A07 |
| Adapt | Select upgrades at safe choice states → specialize → respond to evolving pressure | A06, A08 |
| Complete | Finish contracts → face Daemon → face Moderate → choose legal Extraction → hold → terminal card | A09, A10 |
| Learn | View incident summary → inspect causality and personal replay → retry or change loadout | A11, A12 |
| Return | Resume settings and profile → daily seed/ghost → complete again without stale state | A11, A13 |

## User stories

1. As a new player, I want a short interactive tutorial, so that I understand movement, dodge, sensing, firing and the objective before a scored run.
2. As a keyboard player, I want remappable controls and predictable input, so that I can play without a controller.
3. As a controller player, I want complete menu and gameplay navigation, so that no mouse is required.
4. As a player with sensory needs, I want reduced motion, flashes, camera shake, contrast, text and sound options, so that I retain every gameplay cue.
5. As a player, I want coverage and Detection State to be readable, so that I know why enforcement changes.
6. As a cautious player, I want alternate cover routes and local suppression, so that quiet play is viable.
7. As an aggressive player, I want high-risk Camera destruction and combat rewards, so that disruption is viable without being universally optimal.
8. As a player, I want local Confidence and network relays, so that breaking contact has a visible effect distinct from global Exposure.
9. As a player, I want network nodes to telegraph state and countermeasure effects, so that I can predict their impact.
10. As a player, I want enemy roles and coordination to be differentiated, so that positioning and weapon choices matter.
11. As a player, I want readable attack windups, damage origins and interrupts, so that losses are attributable.
12. As a player, I want the three established weapons plus one earned fourth loadout, so that multiple play styles are available without an equipment grind.
13. As a player, I want Sync to be earned by an understandable action, so that skill, not hidden randomness, produces the payoff.
14. As a player, I want meaningful countermeasure branches and specializations, so that a build changes tactics instead of just increasing numbers.
15. As a player, I want optional high-risk side objectives, so that I can choose between time, risk and reward.
16. As a player, I want each district to have a recognizable gameplay and visual identity, so that the city is memorable and navigable.
17. As a player, I want a connected but bounded city with stairs, ramps and alternate paths, so that geometry creates tactical choices.
18. As a player, I want physical-looking cover and hazards to agree with collision, so that artwork never lies.
19. As a player, I want varied weather and time-of-day, so that the city feels alive without unfair loss of readability.
20. As a player, I want escalating pressure and recoverable moments, so that difficulty has rhythm rather than constant clutter.
21. As a player, I want both bosses to have readable phase changes and arena interactions, so that victories demonstrate mastery.
22. As a player, I want extraction alternatives with visible tradeoffs, so that finishing a run is a decision rather than a fixed walk.
23. As a player, I want death, success, abandonment and invalid results to be distinct, so that progress is not misreported.
24. As a returning player, I want stable seeded daily layouts and per-loadout bests, so that I can compare my own runs fairly.
25. As a returning player, I want a verified ghost and replay scrub at safe checkpoints, so that I learn from prior routes.
26. As a player, I want same-seed retry and a safe Court rehearsal, so that I can practice without modifying ranked records.
27. As a player, I want local saves to survive interrupted writes, so that progress is not lost unnecessarily.
28. As a player, I want a clear private incident receipt and minimal public share text, so that private diagnostics do not leak.
29. As a player, I want quality presets and predictable frame pacing, so that lower settings retain the same authoritative game.
30. As a developer, I want headless deterministic tests and exact run identity, so that I can isolate changes from rendering.
31. As a level designer, I want validated chunk and world recipes, so that every supported seed remains reachable and playable.
32. As an artist, I want reproducible editable sources and material/LOD standards, so that visual assets can be improved independently.
33. As a tester, I want matched scene cards, raw timing, exported-pack replays and artifact hashes, so that release claims can be audited.
34. As an operator, I want an offline package with rollback and version manifests, so that the prior edition remains usable.

## Design decisions

- Keep the surveillance thesis, identity, established weapons, daily structure, fixed ticks and transparent feedback; extend rather than freeze their rules. See mechanics, tuning and the baseline contract.
- Three modes use shared contracts and deterministic seeded generation. Every required objective must be reachable for each admitted seed; optional paths cannot be prerequisites hidden from the player.
- The 3D world is a constrained tactical perspective with gameplay on explicit navigable surfaces and authored height links. Buildings are not all enterable. No uncontrolled free-camera exploit or physics-driven authority.
- Standard uses the full district route with branch objectives; Quick uses a shorter validated route graph; Daily uses a standardized profile, fixed difficulty and seed independent of locale or network. Exact limits in mechanics, tuning-and-encounters.md and gameplay-v3.json.
- Start with Windows private x64 builds; additional devices become supported only after their own evidence gate. A mobile-quality profile is a separate engineering target, not a false compatibility claim.
- New saves and tapes remain isolated. No silent migration or invalid cross-edition comparison. Existing legacy data may be imported only as read-only historical summaries after a later ADR.

## Testing decisions and seams

Use the highest meaningful seam: Kernel reset/step/snapshot/digest, WorldRecipe validation, shell user workflow, archive admission/recovery, exported package and native capture. Public-seam tests plus independent expected results; do not reproduce implementation logic in assertions. Detailed gates in acceptance.md. These seams are selected under the delegated design authority; no personal confirmation or actual tests claimed.

## Out of scope for first release

MMO, online PvP/leaderboards, real camera feeds, personal tracking, real-world enforcement bypass, worldwide city simulation, photorealism claim without evidence, fully enterable buildings, extensive vehicle driving, destructible entire city, monetization, live service, public distribution or mandatory Rust rewrite. Future decisions can extend scope after the initial product qualifies.
