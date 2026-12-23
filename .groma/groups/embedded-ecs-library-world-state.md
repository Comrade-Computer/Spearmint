---
type: Groma Group
title: World state
groma:
  id: embedded-ecs-library-world-state
description: Represents entities, selects them by component and applies changes.
---

Queries read a snapshot of the world. Mutations describe deferred changes, so the simulation can apply them in sequence to the full world after a system finishes.

## Members

- [World and entity model](../systems/spearmint/containers/embedded-ecs-library/components/world.md "world")
- [Entity queries](../systems/spearmint/containers/embedded-ecs-library/components/query.md "query")
- [Entity mutations](../systems/spearmint/containers/embedded-ecs-library/components/mutation.md "mutation")
