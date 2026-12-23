defmodule Spearmint.Example.System.Collision.TickHandler do
  use Spearmint.Query
  require Spearmint.Query
  require Spearmint.Mutation

  alias Spearmint.Mutation
  alias Spearmint.Example.Component

  use Spearmint.EventHandler,
    event: Spearmint.Event.Tick,
    query_vector: [
      query do
        include(Component.Position)
        include(Component.Velocity)
        anyway(Component.Frozen)
      end,
      query do
        include(Component.Position)
        exclude(Component.Velocity)
      end
    ],
    handler_function: fn [mover_entity, stationary_entity],
                         %{Component.Position => positions, Component.Velocity => velocities} ->
      position = positions[stationary_entity].x
      new_velocity = Integer.floor_div(velocities[mover_entity].dx, 2)

      if positions[mover_entity].x == position do
        {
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
          ],
          []
        }
      else
        {[], []}
      end
    end
end
