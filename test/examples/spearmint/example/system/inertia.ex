# Copyright (C) 2026 Aaron Schmidlkofer

defmodule Spearmint.Example.System.Inertia do
  use Spearmint.Mutation
  use Spearmint.Query
  use Spearmint.EventHandler

  require Spearmint.Example.Query.Movement
  alias Spearmint.Example.Component

  use Spearmint.System,
    event_handlers: [
      handler(
        event: Spearmint.Event.Tick,
        query_vector: Spearmint.Example.Query.Movement.moving(),
        handler_function: &handle_tick/2
      )
    ]

  defp handle_tick(
         [target_entity],
         %{Component.Position => positions, Component.Velocity => velocities}
       ) do
    {
      [
        mutation do
          target(target_entity)

          attach(%Component.Position{
            x: positions[target_entity].x + velocities[target_entity].dx
          })
        end
      ],
      []
    }
  end
end
