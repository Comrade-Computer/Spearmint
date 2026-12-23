---
type: C4 System
title: Spearmint
status: stable
groma:
  id: spearmint
description: An entity component system (ECS) for caller-driven simulations in Elixir.
---

Developers describe behavior with queries and event handlers. They can advance a frame by sending a Tick event to a simulation configured to handle it. The caller retains the returned world between calls and controls the pace of the simulation.
