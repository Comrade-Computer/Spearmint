---
type: C4 Component
title: Entity queries
status: stable
groma:
  id: query
  parent: embedded-ecs-library
  code:
    - scanner: elixir
      file: lib/spearmint/query.ex
description: Selects live entity IDs by component presence or absence.
---

Spearmint.Query pairs component declarations with filters. Starting from all live IDs, include and exclude narrow the set in sequence. The anyway macro makes a component available to the handler without requiring an entity to have it.

## Relationships

| Source | Target | Description | Technology |
| --- | --- | --- | --- |
| [lib/spearmint/query.ex](../../../../../../lib/spearmint/query.ex) | [lib/spearmint/world.ex](../../../../../../lib/spearmint/world.ex) | Enumerates live entities | World.LiveEntities protocol |
