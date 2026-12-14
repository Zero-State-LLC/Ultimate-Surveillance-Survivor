# Density Combat Upgrade Specification

**Status:** Proposed executable artifact for Spec Kit / Pocock workflow.  
**Parent:** [USS-SPEC] issue #2.  
**Related:** specs/mechanics.md (M04, M06), specs/architecture.md (3D presentation), specs/acceptance.md (A05, A08, A14, A15), contracts/gameplay-v3.json, docs/native-performance.md.

## Problem

Current combat is sparse relative to successful bullet-heaven and survivor games (Vampire Survivors, Brotato, Halls of Torment). Live enemy caps around 160 constrain density, spectacle, and the feeling of a living surveillance network under pressure. Visual presentation does not yet fully exploit Godot 4.7.2 Forward+ for high entity counts while remaining readable.

## Solution

Introduce a hybrid high-density presentation layer driven exclusively by the existing deterministic 60 Hz kernel. Mass entities (fodder enemies, projectiles, ambient VFX) use MultiMeshInstance3D + Vertex Animation Textures. Critical actors remain individual nodes. Director and weapon systems scale density and pattern complexity with Exposure and Detection State. All changes are versioned, evidence-gated, and preserve the surveillance thesis.

## MultiMesh + VAT Architecture

### Mandatory Setup Order
```gdscript
var mm := MultiMesh.new()
mm.transform_format = MultiMesh.TRANSFORM_3D
mm.use_colors = true
mm.use_custom_data = true
mm.mesh = preloaded_mesh
mm.material = shared_material  # or set on MultiMeshInstance3D
mm.instance_count = MAX_PER_CHUNK  # e.g. 2048; never change after this
# Then assign to MultiMeshInstance3D and set custom_aabb
```
Setting instance_count after format flags silently ignores later changes and clears buffers.

### Runtime Control
- Pre-allocate once at max.
- Set `visible_instance_count` to the live count from the kernel projection each tick.
- Pack active instances at the front of the buffer for cache locality.
- Prefer bulk assignment: build `PackedFloat32Array` of size `visible * 20` (12 transform + 4 color + 4 custom) and set `multimesh.buffer` (or RenderingServer.multimesh_set_buffer) once per dirty chunk.
- Optional: maintain previous buffer for `set_buffer_interpolated`.

### VAT Animation
- Bake skeletal or keyframed animations to VAT textures in Blender (vertex positions + normals).
- Shader reads VAT using `INSTANCE_CUSTOM`:
  - `.x` = animation time / offset
  - `.y` = track index
  - `.z` = blend weight
  - `.w` = intensity (hit flash, scale, etc.)
- Recommended tooling: antzGames Godot_Vertex_Animation_Textures_Plugin or equivalent OpenVAT pipeline. Mesh vertex count kept modest.
- No AnimationPlayer or Skeleton3D on MultiMesh entities.

### Spatial Chunking
- Partition Civic Seam into 16–32 chunks (district or sector aligned).
- One MultiMeshInstance3D (or small set per material/archetype) per chunk.
- Kernel spatial structure returns entities whose fixed-point position lies inside the chunk bounds.
- Only on-screen or recently dirty chunks receive buffer updates.
- Each MultiMeshInstance3D has a tight `custom_aabb` so Godot can frustum-cull the entire batch.
- This compensates for MultiMesh's lack of per-instance culling.

### Hybrid Rendering
- MultiMesh + VAT: mass enemies, projectiles, simple VFX.
- Individual MeshInstance3D / GPUParticles3D: player, Grid Daemon, Algorithmic Moderate, key relays, high-priority telegraphs, Exposure indicators.
- Ensures independent culling, unique materials, and maximum legibility for critical cues.

### Kernel / Presentation Boundary
- Kernel owns all positions (fixed-point), velocities, states, projectiles, sensing, and outcomes.
- Presentation consumes read-only snapshot each tick.
- Projection function copies only live, visible-chunk entities into the corresponding MultiMesh buffers.
- No collision shapes, Area3D, or physics on MultiMesh instances. Collision remains kernel integer sweeps or separate proxy data.
- Disabling the presentation layer must leave all digests and receipts identical.

## Phases (Vertical Slices)

### Phase 1: Density Infrastructure
Entity pools, MultiMesh setup, bulk buffer projection, visible_instance_count, basic chunking.  
Acceptance: 1000 static instances sustained at 60 FPS on reference hardware; kernel digest unchanged when presentation is stubbed; no AABB recalculation spikes.

### Phase 2: Animated Hordes
VAT for 2–3 fodder archetypes. INSTANCE_CUSTOM driven playback and hit feedback.  
Acceptance: distinct animations visible; no CPU skeleton cost; density targets held.

### Phase 3: Projectile Density & Patterned Hell
MultiMesh projectiles. Exposure-scaled patterns (rings, spirals, walls) with clear authority-matched telegraphs. Director token and Detection State ramps.  
Acceptance: patterns readable; deaths attributable; no silent damage.

### Phase 4: Weapon & Countermeasure Evolutions
Exposure-tied evolutions (Civic Pulse beams, Chorus echo multiplication, Afterimage decoy fields, Arc Loom subgraph disable). Countermeasure synergies. All deterministic and receipt-recorded.  
Acceptance: every loadout remains viable; existing golden vectors extended not broken; no new randomness.

### Phase 5: Visual Spectacle & Qualification
Neon particles, dynamic lighting, wet materials, district identity. Full accessibility matrix re-verified. Performance receipts vs current baselines.  
Acceptance: critical cues survive all presets; p95/p99 and soak relative to docs/native-performance.md documented; evidence attached.

## Constraints & Success Criteria
- No change to kernel authority or existing ruleset identity without explicit version bump.
- Quiet and disruption paths remain viable.
- All existing acceptance gates A01–A20 either stay green or receive new labeled evidence.
- Reference hardware: current RTX 5060 Ti baselines.
- Offline only. No public distribution claims.

## References
Godot docs: MultiMesh, Using MultiMesh, Vertex Animation with Instancing. Existing architecture.md already notes MultiMesh and chunking.
