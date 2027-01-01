defmodule Spearmint.Experiment.Component.Frozen do
  defstruct []
end

defmodule Spearmint.Experiment.Component.Position do
  defstruct x: 0
end

defmodule Spearmint.Experiment.Component.Velocity do
  defstruct dx: 0
end

defmodule Spearmint.Experiment.System.Collision.TickHandler do
  use Spearmint.Query
  use Spearmint.Mutation

  require Spearmint.Query
  require Spearmint.Mutation
  alias Spearmint.Experiment.Component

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
            mutation do
              target(mover_entity)
              detach(Component.Position)
              detach(Component.Velocity)
              detach(Component.Frozen)
            end,
            mutation do
              target(stationary_entity)
              attach(%Component.Velocity{dx: new_velocity})
            end,
            mutation do
              fresh()
              attach(%Component.Position{x: position})
              attach(%Component.Velocity{dx: new_velocity * -1})
            end
          ],
          []
        }
      else
        {[], []}
      end
    end
end
