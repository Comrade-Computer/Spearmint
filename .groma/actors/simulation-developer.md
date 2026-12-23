---
type: C4 Actor
title: Simulation developer
status: stable
groma:
  id: simulation-developer
description: Builds simulations and drives them from an Elixir application.
---

Defines event and component structs, writes handler functions and chooses a system schedule. The developer supplies the initial world and decides when to advance it.

## Relationships

| Source | Target | Description | Technology |
| --- | --- | --- | --- |
| [Simulation developer](simulation-developer.md "simulation-developer") | [Simulation schedule and event queue](../systems/spearmint/containers/embedded-ecs-library/components/simulation.md "simulation") | Drives simulation frames | Elixir handle_event/2 |
| [Simulation developer](simulation-developer.md "simulation-developer") | [Event handler execution](../systems/spearmint/containers/embedded-ecs-library/components/event-handler.md "event-handler") | Defines event behavior | use Spearmint.EventHandler |
