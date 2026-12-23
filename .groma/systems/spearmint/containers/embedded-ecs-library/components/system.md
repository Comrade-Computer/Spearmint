---
type: C4 Component
title: ECS system dispatch
status: stable
groma:
  id: system
  parent: embedded-ecs-library
  code:
    - scanner: elixir
      file: lib/spearmint/system.ex
    - scanner: elixir
      file: lib/spearmint/system/phi.ex
      symbol: Spearmint.System.Phi
    - scanner: elixir
      file: lib/spearmint/exception/duplicate_handler.ex
      symbol: Spearmint.Exception.DuplicateHandlerError
description: Routes each supported event type to one handler within a system.
---

Spearmint.System gathers component requirements and triggers from the configured handlers. Duplicate triggers in one system raise DuplicateHandlerError at compile time. Different systems can respond to the same event in schedule order.

## Relationships

| Source | Target | Description | Technology |
| --- | --- | --- | --- |
| [lib/spearmint/system.ex](../../../../../../lib/spearmint/system.ex) | [lib/spearmint/event_handler.ex](../../../../../../lib/spearmint/event_handler.ex) | Delegates matching events | Generated handle_event/2 |
| [lib/spearmint/system.ex](../../../../../../lib/spearmint/system.ex) | [lib/spearmint/world.ex](../../../../../../lib/spearmint/world.ex) | Defines system component maps | use Spearmint.World |
