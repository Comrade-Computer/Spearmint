# Copyright (C) 2026 Aaron Schmidlkofer

defmodule Spearmint.Example.System.Inertia do
  require Spearmint.Query
  require Spearmint.Mutation

  alias Spearmint.Query
  alias Spearmint.Mutation
  alias Spearmint.Example.Component

  use Spearmint.System,
    triggers: [
      {
        Spearmint.Event.Tick,
        {
          [
            Query.compose([
              Query.include(Component.Position),
              Query.include(Component.Velocity),
              Query.exclude(Component.Frozen)
            ])
          ],
          fn [target_entity],
             %{Component.Position => positions, Component.Velocity => velocities} ->
            [
              [
                Mutation.target(target_entity),
                Mutation.attach(%Component.Position{
                  x: positions[target_entity].x + velocities[target_entity].dx
                })
              ]
            ]
          end
        }
      }
    ]
end
