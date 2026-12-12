# Visual and performance benchmark protocol

Reference implementations: the pinned Earth Online native docs and its quality gate (not an approved AAA claim), and SS-godot's integrated evidence. Use the RTX 5060 Ti 16 GB reference desktop if available. Record CPU, RAM, GPU driver, engine revision, renderer, resolution, scale, VSync, cap, export hash, actual scene recipe, sample interval and thermal state. Report machine differences; do not assume identical hardware. Earlier SS-godot recorded segment p95 6.819–12.971ms at 1080p in GL Compatibility; this does not qualify a 3D release or 120 Hz.

## Scene cards (fixed camera paths, matched builds)

1. Residential hero street at game framing, clear daylight, actual movement and occlusion.
2. Transit Cut crossing, foreground buildings, crowd/traffic decor and legal traversal.
3. Civic Plaza surveillance contact and field recovery; HUD, threat and damage legible.
4. Service Seam wet surfaces, shadows, fog and bounded environmental hazards.
5. Grid Junction at night, actual alerts, relay disruption, dense enemies.
6. Authority Court boss phases in motion, simultaneous warning, impact and policy change.
7. Phoenix Steps waterfront, extraction countdown/reset and terminal card.
8. 30s traversal across two chunk boundaries at peak load; no seam, hitch or missing critical cue.
9. Accessibility comparison low/high preset, contrast, reduced motion and 200% text with same tape.
10. Full Quick and Standard run captures, including both choice screens and retry.

Use native release, 1440p or target hardware resolution, fixed seed and camera, manifest next to captures. Capture stills AND motion. Avoid hiding HUD in gameplay cards. Collect before/after from identical inputs. Independent reviewers receive anonymized cards, actual gameplay and rubric, no implementation or prior score. Score each dimension 0–5 with written rationale; weighted score = sum(weight*score/5). Use >=5 reviewers for final, no fabricated reviewers. Critical categories at least 4/5 mean, no critical blocker, overall mean >=85/100; visual improvements must not regress tactical clarity. Earth Online's old recorded verdict was REJECT and current native quality has not been independently verified here.

| Dimension | Weight | Critical |
|---|---:|---|
| Tactical readability and field/geometry truth | 20 | Yes |
| Urban morphology, layout and place identity | 15 | Yes |
| Architecture/material coherence | 15 | Yes |
| Lighting/weather/grounding | 12 | Yes |
| Actor animation, contact and threat telegraphs | 15 | Yes |
| VFX, sound and UI integration | 10 | Yes |
| Technical integrity (no pop/seam/hitch/z-fighting) | 13 | Yes |

## Frame budget

For each target, warm 60s, capture at least 3 full runs plus 30-minute soak and stress separately. Record full per-frame distribution p50/p95/p99/p99.9, max, CPU main/render, GPU timing where supported, draw/instance counts, VRAM/RAM peak and steady-state drift. Separate startup/shader warm-up from gameplay; report both. Reject missing sample intervals. Target 1440p High p95 <=16.67ms/p99 <=22.22ms; 1080p Performance p95 <=8.33ms/p99 <=12.50ms, no >100ms steady-state hitch, peak VRAM target <=12GiB and RAM <=16GiB on reference hardware (measure process allocation carefully). Stress separate: 100k static instances distributed over chunks and 1k simulated entities, scale progressively and report capacity/quality; not an assertion of shipping density, and do not compare stress frames to normal release budgets without disclosure. Peak gameplay target is bounded by content/director caps, not decorative instance count. If CPU or GPU target misses, profile and reduce nonessential quality first; do not remove authoritative cue. Rust/native adoption needs matched improvement and no export/test regression, not a speculative percentage.
