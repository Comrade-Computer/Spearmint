---
type: Groma Flow
title: Advance a collision frame
description: Follow one Tick from collision detection through movement.
groma:
  id: advance-a-collision-frame
---

The collision demo in test/examples schedules Collision before Inertia. This path follows a moving entity at the same position as a stationary one. The next frame starts with the returned world.

## Steps

| From | To | Action |
| --- | --- | --- |
| [Simulation developer](../actors/simulation-developer.md "simulation-developer") | [Simulation schedule and event queue](../systems/spearmint/containers/embedded-ecs-library/components/simulation.md "simulation") | Pass Tick and the current world to handle_event/2. |
| [Simulation schedule and event queue](../systems/spearmint/containers/embedded-ecs-library/components/simulation.md "simulation") | [ECS system dispatch](../systems/spearmint/containers/embedded-ecs-library/components/system.md "system") | Run Collision first. |
| [ECS system dispatch](../systems/spearmint/containers/embedded-ecs-library/components/system.md "system") | [Event handler execution](../systems/spearmint/containers/embedded-ecs-library/components/event-handler.md "event-handler") | Select the collision handler for Tick. |
| [Event handler execution](../systems/spearmint/containers/embedded-ecs-library/components/event-handler.md "event-handler") | [Entity queries](../systems/spearmint/containers/embedded-ecs-library/components/query.md "query") | Find movers with velocity and stationary entities without it. |
| [Entity queries](../systems/spearmint/containers/embedded-ecs-library/components/query.md "query") | [World and entity model](../systems/spearmint/containers/embedded-ecs-library/components/world.md "world") | Start each selection with all live IDs. |
| [Event handler execution](../systems/spearmint/containers/embedded-ecs-library/components/event-handler.md "event-handler") | [World and entity model](../systems/spearmint/containers/embedded-ecs-library/components/world.md "world") | Project each pair for the callback to compare positions. |
| [Event handler execution](../systems/spearmint/containers/embedded-ecs-library/components/event-handler.md "event-handler") | [Entity mutations](../systems/spearmint/containers/embedded-ecs-library/components/mutation.md "mutation") | Check that the requested changes use declared component types. |
| [Simulation schedule and event queue](../systems/spearmint/containers/embedded-ecs-library/components/simulation.md "simulation") | [Entity mutations](../systems/spearmint/containers/embedded-ecs-library/components/mutation.md "mutation") | Apply the collision changes in order. |
| [Entity mutations](../systems/spearmint/containers/embedded-ecs-library/components/mutation.md "mutation") | [World and entity model](../systems/spearmint/containers/embedded-ecs-library/components/world.md "world") | Strip the mover, give the stationary entity velocity and create a fresh moving entity. |
| [Simulation schedule and event queue](../systems/spearmint/containers/embedded-ecs-library/components/simulation.md "simulation") | [ECS system dispatch](../systems/spearmint/containers/embedded-ecs-library/components/system.md "system") | Run Inertia on the updated world. |
| [ECS system dispatch](../systems/spearmint/containers/embedded-ecs-library/components/system.md "system") | [Event handler execution](../systems/spearmint/containers/embedded-ecs-library/components/event-handler.md "event-handler") | Compute new positions for moving entities. |
| [Simulation schedule and event queue](../systems/spearmint/containers/embedded-ecs-library/components/simulation.md "simulation") | [Entity mutations](../systems/spearmint/containers/embedded-ecs-library/components/mutation.md "mutation") | Apply position changes before returning the world and processed Tick. |
