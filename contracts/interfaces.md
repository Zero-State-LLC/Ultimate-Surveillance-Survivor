# Contract boundaries and state transitions

The following are initial public seams. JSON wire fixtures and exact cross-language integer serialization must be implemented and versioned before runtime behavior; no new runtime implementation is certified by this document.

## Kernel

`reset(identity, world_recipe) -> Result<Snapshot, InvalidIdentity|InvalidWorld>`; `step(Command) -> Result<StepResult, InvalidCommand|Terminal>`; `snapshot() -> Snapshot`; `digest() -> hex_sha256`; `forecast(query) -> readonly GeometryFacts`; `receipt() -> optional<Receipt>`. The shell sends a single normalized command per accepted tick. Runtime may implement this seam in GDScript initially or a qualified Rust backend behind the same interface; never run two authorities for a player session.

Identity: rulesetVersion, contentVersion, arenaVersion, generatorVersion, commandVersion, replayVersion, profileVersion, seed (canonical uint64 encoded as decimal string across JSON), mode, difficulty, loadout, recipeDigest. Unknown identity rejected before tick 1. All command integers must be in bounds: tick (next expected positive integer), moveX/moveZ in [-127,127], dodge/targetCycle/interact booleans, choiceId nullable stable string valid only when pending. Validate types and unknown fields. Normalization once, record accepted input only. A pause never advances time. An invalid step changes no authoritative state.

`Snapshot` is a read-only projection: identity, tick, player HP/pose/status, Exposure/Detection State, Camera fields and node states, visible/persistent world facts, squad/enemy roles and poses, attack/hazard forecast, contracts/objectives, choices, boss phases, extraction, stats and limits. Snapshot consumers cannot mutate kernel-owned data. Store entity IDs as stable decimal strings at JSON boundary; numeric ordered compare internally. Godot Vector3/float data may exist only in projection. `Event`: phase, tick, ordinal, eventType, primaryId, secondaryId, insertionSeq, typed payload. Events sorted by phase, ordinal, numeric IDs, insertion sequence. Version event catalog; consumers fail clearly on unsupported authoritative records. Event delivery idempotent by run identity/tick/ordinal/sequence. Display never infers damage from particles.

## Authoritative tick sequence

1. Validate identity/command, reject terminal, consume valid command and pending choice; increment tick only on accept.
2. Timers, statuses, cooldowns, weather/hazard transitions, expiry; reset per-tick collections.
3. Player motion/dodge through quantized surfaces and committed solids; AI intentions and navigation use prior accepted alerts.
4. Sample sensor contacts, geometry and provisional Confidence; create attack intentions and allocate projectiles in stable order.
5. Sweep projectiles and attack intersections; order hits; apply damage, status and valid interactions; retire destroyed nodes and entities. Commit coverage/solid changes; discard invalidated contacts and relay deliveries. Recompute provisional Confidence for surviving nodes only. Emit damage/destruction facts once.
6. Deliver eligible prior alerts on live edges; enqueue new threshold-crossing alerts for future ticks; resolve bounded propagation and deduplication. No same-tick relay chain.
7. Contact damage and Player terminal death; dead Player never enters success.
8. Resolve surviving contact/alert Exposure, ordered tamper and pulse events, recovery/clamp, final Detection State and Lockdown latch. Emit at most one final state transition.
9. Resolve contract completion, choice offers, director budgets and spawn candidates; validate geometry before insertion. Boss phase transitions, release effects and Extraction arming occur in documented order; no further success if dead.
10. Resolve Extraction occupancy, countdown, reset or success. Finalize terminal precedence (invalid > death > success when applicable); emit ordered facts, canonical state digest and typed receipt. Once terminal, future calls never advance tick.

**Canonical state:** integers only (uint64 as canonical strings in JSON, decimal integers otherwise), stable arrays, sorted UTF-8 JSON keys, no whitespace, SHA-256; include identity, full authoritative world state/recipe digest, RNG streams, allocator, pending commands/choices, timers, queues, director/AI state, status, contracts, camera graph, progression, outcomes. Exclude renderer, wall-clock, settings, cosmetic RNG, animations/audio. Cross-language parity tests for exact serialization and RNG vectors. Changes to ordering/numeric behavior require ruleset version bump and migration note.

## WorldRecipe

Input: generator version, arena version, seed, mode, pinned recipe and content digests. Output: canonical sorted districts, sectors, surfaces, links, solids, cover, Camera/Relay sockets and graph, objective slots, spawn slots, Extraction candidates, chunk asset references, transform metadata, recipe digest. Chunk coordinates are fixed 128m grid initial target; district IDs are independent. Graph validator checks connectivity, route feasibility, objective placement, no solid overlap, height link validity, legal start/exits and spawn visibility. Same identity gives identical recipe bytes. Unknown version or invalid geometry fails before start; bounded retries may derive deterministic sub-seed, record it, and never silently substitute a map. Rendering chunks cannot change recipe. Streaming uses immutable snapshots and generation tokens; stale async results discarded. Do not admit an unvalidated authored/generated recipe.

## Shell / storage / renderer

Shell is sole input owner. `InputAdapter.sample -> Command`, `RunController.start/pause/resume/choose/retry/abandon`, `Archive.load/commit/verify`, `Renderer.present(Snapshot, Events, QualityPreset)`, `Audio.consume(Events)`. Archive uses distinct namespace, staged validation, atomic rename where supported, verified backup. Schema versions and size caps enforced before deserialization/verification. Public incident string generated only from allowlisted fields. Ghost verifier consumes a compatible tape in an isolated kernel; obsolete request generation cannot publish. Renderer may drop cosmetic effects, not authoritative cue or event. Stream worker cannot call unsafe scene-tree APIs; transfer immutable ready results and install on permitted thread. Define generation/version tokens and bounded queues.

## Native bridge candidate

Prefer offline Rust world cooker or pure geometry crate behind CLI before a GDExtension. Optional native simulation exposes same kernel seam with batched arrays and explicit ownership; no per-agent FFI call, no GPU readback every tick, no raw object lifetime crossing. Native failures are typed, detected at load; unsupported targets use qualified GDScript fallback or are declared unsupported. No dual live authority. Version ABI and dependencies, test unload/reload, error paths, desktop exports and target matrix.

## Candidate binding

[Ultimate candidate 001](candidate-001.md) fixes the initial wire, numeric, recipe and registration conventions. [ADR 0005](../docs/adr/0005-implementation.md) selects GDScript and defers the optional native bridge.

## Squad practice adapter

[Patrol 001](../docs/squad-practice.md) adds an isolated study discriminator to the admitted Standard recipe and movement identity. The route accepts an explicit loadout and difficulty. Phase 3 coordinates against the last completed contact snapshot. Phase 9 settles budget and admissions against this tick's Exposure if alive. The director snapshot includes the RNG words, district budgets, pending warning, reports and deadlines. The combat snapshot owns actor statuses, committed forecasts and projectiles. Earlier study identities keep their original tapes. Never accept practice hashes as ranked replay results.

Patrol 002 replaces 001 for new practice. Alternate arrival positions, circuit goals and the per-archetype warning deadline change the simulation. The study discriminator is part of the hash. Keep 001 evidence at 56a6bdf and never relabel its tapes. Trace and Network practice retain their prior identities.

## Workshop 001

`civic-workshop-001` adds a build snapshot, progress, unique node credits and deterministic offers to Patrol 002. Choices use random stream domain 2. While pending, the only accepted command names an offered ID, carries the next expected tick and has otherwise neutral fields. This transaction closes the offer without consuming a movement tick. It appends a phase 10 choicePicked fact using the saved next ordinal and insertion sequence of the frozen tick. The next movement command uses the same expected tick. Invalid input and pause preserve the offer and RNG. The trace is ordered by accepted command, including choices. Rehearsal identities cannot qualify as campaign runs.

[Workshop behavior](../docs/workshop.md) includes current perk effects and practice checkpoints. The contact state owns Jammer rounding carry and Ghost raw contact. The build determines cadence, suppression duration and continuation rules. An interruption clears the shell's uncommitted button presses. Controller and keyboard samples both require neutral input after selection.

## Contracts 001

`civic-contracts-001` reuses the Workshop frame. For each accepted active frame record the separate side decision string, empty by default, or `accept` or `decline` while a job is available. Rejected frames and pending selections cannot change a side job. This study has no ranked command encoding. Use [the route tapes](../tests/contracts/complete.gd) for reproduction.

The kernel resolves death before phase 9 objectives. Core and side completion can queue protected selections in that order. Phase 10 picks retain the frozen tick and advance event ordinals even on chained offers. The state hash includes job history, remaining time, gates, queued rewards, active guard, director reservation and deadlines. The restored link updates traversal and the displayed route together. Standard reserves two milestone perks. The first follows the Grid Relay and the second is reserved for the Daemon checkpoint.

## Daemon 001

`civic-daemon-001` extends Contracts practice with a post-core encounter, slot 115 interaction, Court gate and second milestone. The original Contracts tape retains its earlier identity. [Grid Junction](../docs/grid-daemon.md) defines phase boundaries, floor rings, interruption, recovery and victory. The encounter owns the clock, actor allocation and ordered facts. Each accepted projectile or bounce uses the same phase clamp. The node pass flushes late hit facts before the single contact settlement. Only a living player receives the release, Court gate and reward. The actor and warning use the existing combat snapshot for display. Daemon state includes phase deadlines and the relay hold. The observed rehearsal cannot award ranked progress.

## Court 001

`civic-court-001` carries the build, side history, gates, Exposure and combat timeline from Grid Junction to Authority Court. It retains the defeated Daemon snapshot and exposes a separate Moderate snapshot with policy, transition deadline, attack geometry and vulnerability interval. Movement and sensing use the same start-of-tick policy even when a later hit ends that phase. A living clear emits extractionArmed once and unlocks the moderate gate without reducing Exposure. See [Authority Court](../docs/authority-court.md) for the review route.

## Extraction study · U-14

`civic-extraction-001` extends Court 001 only when explicitly requested through the extraction entry point. Earlier studies and tapes keep their own identities. After a living core and both boss clears, the snapshot exposes `extraction.routes`, each with kind, surface, fixed-point position, radius, required ticks and a finite pressure cap. Token completion and the restore gate enable their respective alternates. Preview selection belongs to presentation. Only occupancy changes the authoritative active kind and hold.

On living ticks the director considers the new occupancy for pressure. A hold reserves a finite response with previously earned district tokens. Each admitted arrival debits its profile cost from existing balances in recipe order. A warning never spends tokens. The warning lasts 60 ticks and arrivals stay at least 120 ticks apart within the sector. An interrupted hold cancels its uncommitted dispatch, preserves unused capacity and leaves committed actors in play. The dispatcher skips arrivals that would fall at or after success.

Phase 10 emits exitReset on departure and exitEntered on fresh entry, in that order for a direct switch. A lethal tick skips occupancy credit. A living uninterrupted hold sets won and terminal `extracted`. The only terminal fact is studyEnded. Further commands return Terminal and leave the digest unchanged. See [routes and evidence](../docs/extraction.md).
