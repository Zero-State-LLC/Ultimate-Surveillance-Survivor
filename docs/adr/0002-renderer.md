# ADR 0002: Godot-first 3D, conditional native acceleration

Status: accepted design direction, renderer/backend and native admission qualification pending WF-03/WF-04.

Keep Godot as sole live renderer and app host. Begin with Forward+ desktop candidate, data-oriented GDScript kernel, batched world/actor presentation. Prototype CPU-only Earth Online crate reuse or offline cooker, qualify optional Rust GDExtension only at measured bottlenecks. Avoid two GPU devices/render pipelines and speculative rewrite. Revisit on measured bottleneck, missing critical feature, export failure or unsupported platform. A failed native spike is not a failure of the entire product; choose simpler Godot-only path and record rationale.
