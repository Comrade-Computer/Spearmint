---
type: C4 Component
title: World and entity model
status: stable
groma:
  id: world
  parent: embedded-ecs-library
  code:
    - scanner: elixir
      file: lib/spearmint/world.ex
    - scanner: elixir
      file: lib/spearmint/world/phi.ex
      symbol: Spearmint.World.Phi
    - scanner: elixir
      file: lib/spearmint/entity.ex
      symbol: Spearmint.Entity
description: Stores component values in maps keyed by entity ID.
---

Spearmint.World generates a struct with one map per configured component type. LiveEntities collects the binary IDs present in at least one map. Projection copies only selected IDs into a narrower world. A world configured with a zero-argument ID generator also implements Fresh.
