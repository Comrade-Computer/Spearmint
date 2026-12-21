# Copyright (C) 2026 Aaron Schmidlkofer

defmodule Spearmint.Example.System.Inertia do
  require Spearmint.Query
  require Spearmint.Mutation

  alias Spearmint.Mutation
  alias Spearmint.Example.Component

  require Spearmint.Example.Query.Movement

  use Spearmint.System,
    triggers: [
      {
        Spearmint.Event.Tick,
        {
          Spearmint.Example.Query.Movement.moving(),
          &handle_tick/2
        }
      }
    ]

  defp handle_tick(
         [target_entity],
         %{Component.Position => positions, Component.Velocity => velocities}
       ) do
    [
      Mutation.build(
        Mutation.target(target_entity),
        [
          Mutation.attach(%Component.Position{
            x: positions[target_entity].x + velocities[target_entity].dx
          })
        ]
      )
    ]
  end
end
