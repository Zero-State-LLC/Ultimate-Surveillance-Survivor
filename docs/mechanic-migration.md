# Mechanic-by-mechanic migration register

Primary evidence: [SS-godot Signal & Noise weapon contract](https://github.com/Zero-State-LLC/SS-godot/blob/5cde476fc50e22828631e03174d700b4691ab15b/docs/signal-weapons.md), edition contract and architecture at the same pin. This register is initial and must be reconciled against actual source by WF-01. It distinguishes existing mechanics from new design and prevents accidentally shipping the same game with different artwork. `KEEP` means preserve the invariant or player-facing concept, not byte-for-byte implementation.

| Existing system | Decision | Ultimate change and evidence |
|---|---|---|
| Fixed 60 Hz kernel, stable IDs, exact replays | KEEP + UPGRADE | Preserve authority; extend state/commands/geometry/alert queue and versioned digest; A12 |
| Movement/dodge, Q8, ground projection | UPGRADE | 3D walkable surfaces, ramps, explicit height links, revised dodge/invulnerability, quantized axes; A02/A04/A05 |
| Eight selected standard Cameras, three-hit destruction | UPGRADE | 8–16 designated cameras, scanning/mobile sensors, relays, permanent vs temporary disruption, new placement/field validation; A03/A07 |
| Exposure/Detection State/Lockdown | UPGRADE | Separate confidence and relayed alerts, revised bounded per-tick exposure and recovery floor, preserve latch/release and source attribution; A03/A07 |
| Tamper Spike/Network Blackout | UPGRADE | Permanent per-camera spike, scaled capped recovery floor, live suppression distinct from persistent achievement, optional blackout; A07/A10 |
| Automatic targeting, sweep, warning forecast | UPGRADE | Add stable target cycle, shared 3D registered geometry and height-surface tests, exact wall ties; A05 |
| Civic Pulse Focus | UPGRADE | Preserve confirmed sequence and bounded launch ledger, revised cadence/signature and combined grant opportunities; A06 |
| Chorus echoes/foldback | UPGRADE | Stable branch budget, new target count and status interactions; A06 |
| Afterimage contact/dodge prime | UPGRADE | Raw live coverage, revised Q8 displacement, signature/Sync separation; A06 |
| Three loadouts | UPGRADE | Fourth Arc Loom, unlock after Standard, all builds viable, no stat grind; A06/A13 |
| Sync grant/consume and 3s window | UPGRADE | Keep one slot, next enemy launch consumption, lock and timing; expand earned actions with bounded per-weapon signature and countermeasure triggers; A06 |
| Signal Jammer, Dead Air, Short Memory | UPGRADE | Local relay interaction, coverage/pulse attenuation, suppression/clear tradeoffs; A03/A06/A07 |
| Ricochet Pulse, Long Wire, Closed Circuit | UPGRADE | Preserve continuation origin/tie rules; new 3D ranges, root budget, status integration; A05/A06 |
| Ghost Step, Long Fade, Slipstream | UPGRADE | New dodge, actual raw contact evidence, decoy and duration/cooldown tradeoff; A05/A06 |
| Fixed upgrade choices and 18 builds | UPGRADE | 24 weapon/specialization combinations + finite perks and optional rewards; A06/A08 |
| Five standard archetypes | UPGRADE | Keep identity/telegraphs, add role coordination, scout/warden variants, budget and lost-contact behavior; A05/A08 |
| Encounter director and three mob gates | UPGRADE | Explicit contracts, bounded sector reinforcement, core/side route choices, respite and seeded variants; A08/A09 |
| Daemon release and Captain Court | UPGRADE | Three-phase boss each, fictional disruption, policies, vulnerability and hazard lifecycle; A09 |
| Single Extraction | UPGRADE | Primary + two conditional alternatives; one active hold, explicit prerequisite graph and death precedence; A10 |
| Seven authored districts, visual rail/cover | UPGRADE | Topological validation, 3D visual chunks, seeded objective slots, vertical links and meaningful environment; A04/A14 |
| Baked Node2D renderer and atlas projection | REPLACE | Godot 3D authoritative-data projection; preserve historical oracle, admit editable art or rebuild; A12/A14/A15/A16 |
| Weathered art, cues, facade fade | UPGRADE | PBR, scalable lighting/weather, 3D contact/occlusion, readable field and lethal cues across quality; A14 |
| Audio beds, limited voices and cues | UPGRADE | Spatial audio, adaptive music and bounded cue priorities/captions; A02/A14 |
| Daily UTC seed, medals and ghost | UPGRADE | Preserve stable daily and local bests, add modes/difficulty and richer receipt/replay, separate identities; A11/A13 |
| Menu/title/pause/choices/rehearsal | UPGRADE | Tutorial, loadouts, modes, accessibility, safe checkpoint playback, fresh input; A01/A02/A11 |
| Local city-2 save and tape | REPLACE | Separate ultimate-v3 namespace, new schema, atomic backup, old store untouched; A11/A12 |
| Windows package/unsigned iOS handoff | UPGRADE | Desktop 3D package, separate native mobile support evaluation, no inherited certification; A15/A17/A19 |

Every actual inherited system must appear here or receive a new row before its admission/retirement. Record implementation decision, affected tests, version and evidence. Use legacy parity corridor to verify the transition; new mechanics must demonstrate observable player benefit rather than simply match the old tape.
