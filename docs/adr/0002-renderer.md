# ADR 0002: Godot-first 3D, conditional native acceleration

Partially superseded by [ADR 0005](0005-implementation.md) on 2026-12-12. Godot remains the sole runtime. Forward+ on Vulkan and GDScript are selected for the Windows candidate. The proposed Earth Online crate and native cooker experiments are deferred. Empirical qualification remains open.

## Original direction

Keep Godot as sole live renderer and app host. Begin with Forward+ desktop candidate, data-oriented GDScript kernel, batched world/actor presentation. Prototype CPU-only Earth Online crate reuse or offline cooker, qualify optional Rust GDExtension only at measured bottlenecks. Avoid two GPU devices/render pipelines and speculative rewrite. Revisit on measured bottleneck, missing critical feature, export failure or unsupported platform. A failed native spike is not a failure of the entire product; choose simpler Godot-only path and record rationale.
