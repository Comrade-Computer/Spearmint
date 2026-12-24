defmodule Spearmint.SimulationTest do
  use ExUnit.Case, async: true
  use Spearmint.Mutation
  use Spearmint.Query

  alias Spearmint.Event.Tick

  defmodule Reset do
    defstruct []
  end

  defmodule Prepared do
    defstruct [:id]
  end

  defmodule Finished do
    defstruct [:id]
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
    use Spearmint.EventHandler,
      event: Tick,
      query_vector: [
        query do
          include(Pending)
          anyway(Ready)
        end
      ],
      emits: [Prepared],
      handler_function: fn [id], _world ->
        {[
           mutation do
             target(id)
             detach(Pending)
           end,
           mutation do
             target(id)
             attach(%Ready{})
           end
         ], [%Prepared{id: id}]}
      end
  end

  defmodule PreparedHandler do
    use Spearmint.EventHandler, event: Prepared
  end

  defmodule Prepare do
    use Spearmint.System, event_handlers: [PrepareTickHandler, PreparedHandler]
  end

  defmodule FinishTickHandler do
    use Spearmint.EventHandler,
      event: Tick,
      query_vector: [
        query do
          include(Ready)
          anyway(Done)
        end
      ],
      emits: [Finished],
      handler_function: fn [id], _world ->
        {[
           mutation do
             target(id)
             detach(Ready)
             attach(%Done{})
           end
         ], [%Finished{id: id}]}
      end
  end

  defmodule FinishedHandler do
    use Spearmint.EventHandler, event: Finished
  end

  defmodule Finish do
    use Spearmint.System, event_handlers: [FinishTickHandler, FinishedHandler]
  end

  defmodule ClearResetHandler do
    use Spearmint.EventHandler,
      event: Reset,
      query_vector: [
        query do
          include(Done)
        end
      ],
      handler_function: fn [id], _world ->
        {[
           mutation do
             target(id)
             detach(Done)
           end
         ], []}
      end
  end

  defmodule Clear do
    use Spearmint.System, event_handlers: [ClearResetHandler]
  end

  defmodule ResetAfterPreparation do
    use Spearmint.EventHandler,
      event: Prepared,
      query_vector: [
        query do
          include(Done)
        end
      ],
      emits: [Reset],
      handler_function: fn [_id], _world -> {[], [%Reset{}]} end
  end

  defmodule Cascade do
    use Spearmint.System, event_handlers: [ResetAfterPreparation]
  end

  defmodule CascadingPipeline do
    use Spearmint.Simulation, schedule: [Prepare, Finish, Cascade, Clear]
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
    assert Pipeline.handle_event(%Tick{}, world) == {world, [%Tick{}]}
  end

  test "reset runs only the system subscribed to reset" do
    world = %Pipeline.World{
      Pending => %{"a" => %Pending{}},
      Ready => %{"b" => %Ready{}},
      Done => %{"c" => %Done{}}
    }

    assert Pipeline.handle_event(%Reset{}, world) == {%{world | Done => %{}}, [%Reset{}]}
  end

  test "later systems query the updated world and preserve earlier changes" do
    world = %Pipeline.World{
      Pending => %{"a" => %Pending{}},
      Ready => %{"b" => %Ready{}},
      Done => %{"c" => %Done{}}
    }

    assert {next, [%Tick{}, %Prepared{id: "a"} | finished]} =
             Pipeline.handle_event(%Tick{}, world)

    assert Enum.sort(finished) == [%Finished{id: "a"}, %Finished{id: "b"}]

    assert next == %Pipeline.World{
             Pending => %{},
             Ready => %{},
             Done => %{"a" => %Done{}, "b" => %Done{}, "c" => %Done{}}
           }
  end

  test "generated events run behind queued events and mutate the world before returning" do
    world = %CascadingPipeline.World{
      Pending => %{"a" => %Pending{}},
      Ready => %{},
      Done => %{}
    }

    {final, processed} = CascadingPipeline.handle_event(%Tick{}, world)

    assert processed == [%Tick{}, %Prepared{id: "a"}, %Finished{id: "a"}, %Reset{}]
    assert final == %{world | Pending => %{}}
  end

  test "reversing the schedule leaves newly prepared entities ready until the next tick" do
    world = %Reversed.World{
      Pending => %{"a" => %Pending{}, "b" => %Pending{}},
      Ready => %{},
      Done => %{}
    }

    assert {next, [%Tick{} | prepared]} = Reversed.handle_event(%Tick{}, world)
    assert Enum.sort(prepared) == [%Prepared{id: "a"}, %Prepared{id: "b"}]

    assert next == %Reversed.World{
             Pending => %{},
             Ready => %{"a" => %Ready{}, "b" => %Ready{}},
             Done => %{}
           }

    assert {final, [%Tick{} | finished]} = Reversed.handle_event(%Tick{}, next)
    assert Enum.sort(finished) == [%Finished{id: "a"}, %Finished{id: "b"}]

    assert final == %Reversed.World{
             Pending => %{},
             Ready => %{},
             Done => %{"a" => %Done{}, "b" => %Done{}}
           }
  end
end
