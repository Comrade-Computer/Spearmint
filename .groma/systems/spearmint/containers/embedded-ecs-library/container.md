---
type: C4 Container
title: Embedded ECS library
status: stable
groma:
  id: embedded-ecs-library
  parent: spearmint
  technology: Elixir on the BEAM
description: Generates and runs simulation code with state held in memory by the caller.
---

Spearmint runs inside the calling Elixir application. Macros generate modules at compile time, and the caller passes a world struct to each simulation invocation.
