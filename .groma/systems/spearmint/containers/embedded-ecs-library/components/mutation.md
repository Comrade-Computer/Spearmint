---
type: C4 Component
title: Entity mutations
status: stable
groma:
  id: mutation
  parent: embedded-ecs-library
  code:
    - scanner: elixir
      file: lib/spearmint/mutation.ex
    - scanner: elixir
      file: lib/spearmint/exception/invalid_mutation.ex
      symbol: Spearmint.Exception.InvalidMutationError
description: Builds and applies ordered component changes for one entity.
---

Spearmint.Mutation.apply/2 checks component types against the destination world before resolving a target ID. A fresh target requires the world to implement Fresh. Attach inserts or replaces a value and detach deletes the entry. Each operation passes its updated world to the next.

## Relationships

| Source | Target | Description | Technology |
| --- | --- | --- | --- |
| [lib/spearmint/mutation.ex](../../../../../../lib/spearmint/mutation.ex) | [lib/spearmint/world.ex](../../../../../../lib/spearmint/world.ex) | Updates entity components | Elixir maps and World.Fresh |
