# Copyright (C) 2026 Aaron Schmidlkofer

defmodule Spearmint.Example.System.Collision do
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
              Query.anyway(Component.Frozen)
            ]),
            Query.base_compose(
              Query.include(Component.Position),
              Query.exclude(Component.Velocity)
            )
          ],
          fn [mover_entity, stationary_entity],
             %{Component.Position => positions, Component.Velocity => velocities} ->
            position = positions[stationary_entity].x
            new_velocity = Integer.floor_div(velocities[mover_entity].dx, 2)

            if positions[mover_entity].x == position do
              [
                Mutation.build(
                  Mutation.target(mover_entity),
                  [
                    Mutation.detach(Component.Position),
                    Mutation.detach(Component.Velocity),
                    Mutation.detach(Component.Frozen)
                  ]
                ),
                Mutation.build(
                  Mutation.target(stationary_entity),
                  [
                    Mutation.attach(%Component.Velocity{dx: new_velocity})
                  ]
                ),
                Mutation.build(
                  Mutation.fresh(),
                  [
                    Mutation.attach(%Component.Position{x: position}),
                    Mutation.attach(%Component.Velocity{dx: new_velocity * -1})
                  ]
                )
              ]
            else
              []
            end
          end
        }
      }
    ]
end
