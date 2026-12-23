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

Calling `use Spearmint.Query` imports `query/1`. Each directive takes one component struct module. At compile time, empty blocks, bare literals, unknown directives and incorrect argument counts raise `ArgumentError`. Event handlers use the distinct components in first-seen order to define their projected world.

At runtime, `Query.execute/2` starts with all live IDs and runs the compiled filter in declaration order. `include` keeps entities with a component and `exclude` keeps those without it. `anyway` declares a component without filtering entities.

## Relationships

| Source | Target | Description | Technology |
| --- | --- | --- | --- |
| [lib/spearmint/query.ex](../../../../../../lib/spearmint/query.ex) | [lib/spearmint/world.ex](../../../../../../lib/spearmint/world.ex) | Enumerates live entities | World.LiveEntities protocol |
