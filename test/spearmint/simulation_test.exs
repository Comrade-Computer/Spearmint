defmodule Spearmint.SimulationTest do
  use ExUnit.Case, async: true

  alias Spearmint.Event.Tick

  defmodule Reset do
    defstruct []
  end

  defmodule Pending do
    defstruct []
  end

  defmodule Ready do
    defstruct []
  end

  defmodule Done do
    defstruct []
  end

  defmodule PrepareTickHandler do
    require Spearmint.Query, as: Query
    require Spearmint.Mutation, as: Mutation

    use Spearmint.EventHandler,
      event: Tick,
      query_vector: [Query.compose([Query.include(Pending), Query.anyway(Ready)])],
      handler_function: fn [id], _ ->
        {[
           Mutation.build(Mutation.target(id), [Mutation.detach(Pending)]),
           Mutation.build(Mutation.target(id), [Mutation.attach(%Ready{})])
         ], []}
      end
  end

  defmodule Prepare do
    use Spearmint.System, event_handlers: [PrepareTickHandler]
  end

  defmodule FinishTickHandler do
    require Spearmint.Query, as: Query
    require Spearmint.Mutation, as: Mutation

    use Spearmint.EventHandler,
      event: Tick,
      query_vector: [Query.compose([Query.include(Ready), Query.anyway(Done)])],
      handler_function: fn [id], _ ->
        {[
           Mutation.build(Mutation.target(id), [
             Mutation.detach(Ready),
             Mutation.attach(%Done{})
           ])
         ], []}
      end
  end

  defmodule Finish do
    use Spearmint.System, event_handlers: [FinishTickHandler]
  end

  defmodule ClearResetHandler do
    require Spearmint.Query, as: Query
    require Spearmint.Mutation, as: Mutation

    use Spearmint.EventHandler,
      event: Reset,
      query_vector: [Query.include(Done)],
      handler_function: fn [id], _ ->
        {[Mutation.build(Mutation.target(id), [Mutation.detach(Done)])], []}
      end
  end

  defmodule Clear do
    use Spearmint.System, event_handlers: [ClearResetHandler]
  end

  defmodule Empty do
    use Spearmint.Simulation
  end

  defmodule Pipeline do
    use Spearmint.Simulation, schedule: [Prepare, Clear, Finish]
  end

  defmodule Reversed do
    use Spearmint.Simulation, schedule: [Finish, Prepare]
  end

  test "the default schedule generates an empty world" do
    assert Empty.World.components() == []
    assert Map.from_struct(%Empty.World{}) == %{}
  end

  test "the simulation world includes each scheduled component once" do
    assert Enum.sort(Pipeline.World.components()) == Enum.sort([Pending, Ready, Done])
  end

  test "a trigger with no matches leaves the world unchanged" do
    world = %Pipeline.World{Pending => %{}, Ready => %{}, Done => %{"a" => %Done{}}}
    assert Pipeline.handle_event(%Tick{}, world) == world
  end

  test "reset runs only the system subscribed to reset" do
    world = %Pipeline.World{
      Pending => %{"a" => %Pending{}},
      Ready => %{"b" => %Ready{}},
      Done => %{"c" => %Done{}}
    }

    assert Pipeline.handle_event(%Reset{}, world) == %{world | Done => %{}}
  end

  test "later systems query the updated world and preserve earlier changes" do
    world = %Pipeline.World{
      Pending => %{"a" => %Pending{}},
      Ready => %{"b" => %Ready{}},
      Done => %{"c" => %Done{}}
    }

    assert Pipeline.handle_event(%Tick{}, world) == %Pipeline.World{
             Pending => %{},
             Ready => %{},
             Done => %{"a" => %Done{}, "b" => %Done{}, "c" => %Done{}}
           }
  end

  test "reversing the schedule leaves newly prepared entities ready until the next tick" do
    world = %Reversed.World{
      Pending => %{"a" => %Pending{}, "b" => %Pending{}},
      Ready => %{},
      Done => %{}
    }

    next = Reversed.handle_event(%Tick{}, world)

    assert next == %Reversed.World{
             Pending => %{},
             Ready => %{"a" => %Ready{}, "b" => %Ready{}},
             Done => %{}
           }

    assert Reversed.handle_event(%Tick{}, next) == %Reversed.World{
             Pending => %{},
             Ready => %{},
             Done => %{"a" => %Done{}, "b" => %Done{}}
           }
  end
end
