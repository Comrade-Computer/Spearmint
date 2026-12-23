---
type: Groma Flow
title: Process cascading events
description: Trace the order of events emitted during a single call.
groma:
  id: process-cascading-events
---

The CascadingPipeline example in test/spearmint/simulation_test.exs starts with one pending entity. The processed list records Tick, Prepared, Finished and Reset in that order.

## Steps

| From | To | Action |
| --- | --- | --- |
| [Simulation developer](../actors/simulation-developer.md "simulation-developer") | [Simulation schedule and event queue](../systems/spearmint/containers/embedded-ecs-library/components/simulation.md "simulation") | Submit Tick with one pending entity. |
| [Simulation schedule and event queue](../systems/spearmint/containers/embedded-ecs-library/components/simulation.md "simulation") | [ECS system dispatch](../systems/spearmint/containers/embedded-ecs-library/components/system.md "system") | Run Prepare, which emits Prepared. |
| [Simulation schedule and event queue](../systems/spearmint/containers/embedded-ecs-library/components/simulation.md "simulation") | [Entity mutations](../systems/spearmint/containers/embedded-ecs-library/components/mutation.md "mutation") | Replace Pending with Ready. |
| [Simulation schedule and event queue](../systems/spearmint/containers/embedded-ecs-library/components/simulation.md "simulation") | [ECS system dispatch](../systems/spearmint/containers/embedded-ecs-library/components/system.md "system") | Run Finish, which sees Ready and emits Finished. |
| [Simulation schedule and event queue](../systems/spearmint/containers/embedded-ecs-library/components/simulation.md "simulation") | [Entity mutations](../systems/spearmint/containers/embedded-ecs-library/components/mutation.md "mutation") | Replace Ready with Done. |
| [Simulation schedule and event queue](../systems/spearmint/containers/embedded-ecs-library/components/simulation.md "simulation") | [ECS system dispatch](../systems/spearmint/containers/embedded-ecs-library/components/system.md "system") | Dispatch Prepared. Cascade sees Done and emits Reset behind Finished. |
| [Simulation schedule and event queue](../systems/spearmint/containers/embedded-ecs-library/components/simulation.md "simulation") | [ECS system dispatch](../systems/spearmint/containers/embedded-ecs-library/components/system.md "system") | Process Finished before dispatching Reset to Clear. |
| [Simulation schedule and event queue](../systems/spearmint/containers/embedded-ecs-library/components/simulation.md "simulation") | [Entity mutations](../systems/spearmint/containers/embedded-ecs-library/components/mutation.md "mutation") | Remove Done, leaving no live entities. |
