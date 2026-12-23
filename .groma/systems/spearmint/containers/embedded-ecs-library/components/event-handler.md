---
type: C4 Component
title: Event handler execution
status: stable
groma:
  id: event-handler
  parent: embedded-ecs-library
  code:
    - scanner: elixir
      file: lib/spearmint/event_handler.ex
    - scanner: elixir
      file: lib/spearmint/utility/crossproduct.ex
    - scanner: elixir
      file: lib/spearmint/exception/undeclared_mutation.ex
      symbol: Spearmint.Exception.UndeclaredMutationError
    - scanner: elixir
      file: lib/spearmint/exception/undelcared_emission.ex
      symbol: Spearmint.Exception.UndeclaredEmissionError
description: Runs a callback for each combination of matching entities and checks its outputs.
---

Spearmint.EventHandler streams the Cartesian product of query results. Each callback receives an ordered list of IDs and a world restricted to those IDs and declared component types. All combinations read the same input world. The handler rejects mutations outside its component set and emissions outside its declared event types.

## Relationships

| Source | Target | Description | Technology |
| --- | --- | --- | --- |
| [lib/spearmint/event_handler.ex](../../../../../../lib/spearmint/event_handler.ex) | [lib/spearmint/query.ex](../../../../../../lib/spearmint/query.ex) | Selects matching entities | Query.execute/2 |
| [lib/spearmint/event_handler.ex](../../../../../../lib/spearmint/event_handler.ex) | [lib/spearmint/world.ex](../../../../../../lib/spearmint/world.ex) | Projects selected entities | World.project/2 |
| [lib/spearmint/event_handler.ex](../../../../../../lib/spearmint/event_handler.ex) | [lib/spearmint/mutation.ex](../../../../../../lib/spearmint/mutation.ex) | Checks declared component types | Elixir struct pattern matching |
