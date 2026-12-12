# ADR 0001: New repository and primary baseline

Status: accepted design direction under user delegation, evidence pending.

Use SS-godot 2.0 as primary gameplay oracle, Swift repos as historical contract references. New private monorepo separates new edition identity, specs and runtime. Reuse actual verified behavior where useful; do not modify existing projects, port old saves in place, or repeat the entire Swift-to-Godot conversion. Alternatives rejected: overwrite SS-godot; start from Swift; fork Earth Online as entire game engine. Admission requires pinned checkout, license and source/export fixtures. Revisit only if the local baseline cannot reproduce or permissions prevent necessary source access.
