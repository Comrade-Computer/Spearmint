---
type: Groma Group
title: Event processing
groma:
  id: embedded-ecs-library-event-processing
description: Routes events through scheduled systems and collects their effects.
---

Handlers declare which events they accept. Systems combine handlers, and the simulation uses those declarations to select an ordered subset of systems for each event type.

## Members

- [Simulation schedule and event queue](../systems/spearmint/containers/embedded-ecs-library/components/simulation.md "simulation")
- [ECS system dispatch](../systems/spearmint/containers/embedded-ecs-library/components/system.md "system")
- [Event handler execution](../systems/spearmint/containers/embedded-ecs-library/components/event-handler.md "event-handler")
