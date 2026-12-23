---
type: C4 Component
title: Simulation schedule and event queue
status: stable
groma:
  id: simulation
  parent: embedded-ecs-library
  code:
    - scanner: elixir
      file: lib/spearmint/simulation.ex
    - scanner: elixir
      file: lib/spearmint/simulation/phi.ex
      symbol: Spearmint.Simulation.Phi
    - scanner: elixir
      file: lib/spearmint/event/tick.ex
      symbol: Spearmint.Event.Tick
description: Runs matching systems in order and drains the queue of emitted events.
---

Spearmint.Simulation generates handle_event/2 clauses from the scheduled systems. Each system sees the world after the preceding system’s mutations. Emissions join the tail of the queue after the current event finishes. When the queue empties, the caller receives the final world and the events in processing order. The built-in Tick struct is an ordinary trigger.

## Relationships

| Source | Target | Description | Technology |
| --- | --- | --- | --- |
| [lib/spearmint/simulation.ex](../../../../../../lib/spearmint/simulation.ex) | [lib/spearmint/system.ex](../../../../../../lib/spearmint/system.ex) | Dispatches scheduled events | Generated handle_event/2 |
| [lib/spearmint/simulation.ex](../../../../../../lib/spearmint/simulation.ex) | [lib/spearmint/world.ex](../../../../../../lib/spearmint/world.ex) | Defines the simulation world | use Spearmint.World |
| [lib/spearmint/simulation.ex](../../../../../../lib/spearmint/simulation.ex) | [lib/spearmint/mutation.ex](../../../../../../lib/spearmint/mutation.ex) | Applies pending changes | Mutation.apply/2 |
