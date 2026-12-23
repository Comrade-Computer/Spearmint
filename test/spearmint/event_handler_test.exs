defmodule Spearmint.EventHandlerTest.Vectors do
  @moduledoc false
  use Spearmint.Query

  alias Spearmint.EventHandlerTest.Frozen
  alias Spearmint.EventHandlerTest.Position
  alias Spearmint.EventHandlerTest.Velocity

  defmacro frozen do
    quote do
      [
        query do
          include(Frozen)
        end
      ]
    end
  end

  defmacro movable do
    quote do
      [
        query do
          include(Position)
          exclude(Frozen)
          anyway(Velocity)
        end
      ]
    end
  end
end

defmodule Spearmint.EventHandlerTest do
  use ExUnit.Case, async: true
  use Spearmint.Query

  alias Spearmint.Event.Tick
  alias Spearmint.Exception.UndeclaredEmissionError
  alias Spearmint.Exception.UndeclaredMutationError

  require Spearmint.EventHandlerTest.Vectors, as: Vectors
  require Spearmint.Mutation, as: Mutation

  defmodule Reset do
    defstruct []
  end

  defmodule Advanced do
    defstruct [:id]
  end

  defmodule Pair do
    defstruct [:ids, :projected]
  end

  defmodule Position do
    defstruct [:x]
  end

  defmodule Frozen do
    defstruct []
  end

  defmodule Velocity do
    defstruct []
  end

  defmodule Target do
    use Spearmint.World, components: [Position, Frozen, Velocity]
  end

  defmodule EventOnly do
    use Spearmint.EventHandler, event: Tick
  end

  defmodule Advance do
    use Spearmint.EventHandler,
      event: Tick,
      query_vector: Vectors.movable(),
      emits: [Advanced],
      handler_function: &advance/2

    defp advance([id], projected) do
      %{Position => %{^id => %Position{x: x}}} = projected

      mutations = [
        Mutation.target(id) |> Mutation.build([Mutation.attach(%Position{x: x + 1})]),
        Mutation.target(id) |> Mutation.build([Mutation.detach(Velocity)])
      ]

      {mutations, [%Advanced{id: id}]}
    end
  end

  defmodule Pairs do
    use Spearmint.EventHandler,
      event: Reset,
      query_vector: [
        query do
          include(Position)
        end,
        query do
          include(Position)
          include(Frozen)
        end
      ],
      emits: [Pair],
      handler_function: fn ids, projected ->
        {[], [%Pair{ids: ids, projected: projected}]}
      end
  end

  setup do
    world = %Target{
      Position => %{"a" => %Position{x: 1}, "b" => %Position{x: 2}, "c" => %Position{x: 3}},
      Frozen => %{"c" => %Frozen{}},
      Velocity => %{"a" => %Velocity{}, "c" => %Velocity{}}
    }

    %{world: world}
  end

  test "event is required at compile time" do
    assert_raise KeyError, ~r/:event/, fn ->
      defmodule MissingEvent do
        use Spearmint.EventHandler
      end
    end
  end

  test "event returns the declared event module" do
    assert Pairs.event() == Reset
  end

  test "emits returns the declared event modules" do
    assert Advance.emits() == [Advanced]
    assert Pairs.emits() == [Pair]
    assert EventOnly.emits() == []
  end

  test "a callback can emit multiple declared event types", %{world: world} do
    defmodule MultipleEmissions do
      use Spearmint.EventHandler,
        event: Tick,
        query_vector: Vectors.frozen(),
        emits: [Advanced, Reset],
        handler_function: fn [id], _world -> {[], [%Advanced{id: id}, %Reset{}]} end
    end

    assert MultipleEmissions.handle_event(%Tick{}, world) == {[], [%Advanced{id: "c"}, %Reset{}]}
  end

  test "omitting emits disallows all emissions", %{world: world} do
    defmodule NoDeclarations do
      use Spearmint.EventHandler,
        event: Tick,
        query_vector: Vectors.frozen(),
        handler_function: fn _ids, _world -> {[], [%Reset{}]} end
    end

    assert_raise UndeclaredEmissionError, fn -> NoDeclarations.handle_event(%Tick{}, world) end
  end

  test "an undeclared event after a declared one identifies the event and handler", %{
    world: world
  } do
    defmodule MixedEmissions do
      use Spearmint.EventHandler,
        event: Tick,
        query_vector: Vectors.frozen(),
        emits: [Advanced],
        handler_function: fn [id], _world -> {[], [%Advanced{id: id}, %Reset{}]} end
    end

    error =
      assert_raise UndeclaredEmissionError, fn -> MixedEmissions.handle_event(%Tick{}, world) end

    assert error.message =~ inspect(Reset)
    assert error.message =~ inspect(MixedEmissions)
  end

  test "a later mutation cannot modify a world component omitted from the query", %{world: world} do
    defmodule UndeclaredDetach do
      use Spearmint.EventHandler,
        event: Tick,
        query_vector: Vectors.frozen(),
        handler_function: fn [id], _world ->
          mutations = [
            Mutation.target(id) |> Mutation.build([Mutation.detach(Frozen)]),
            Mutation.target(id) |> Mutation.build([Mutation.detach(Velocity)])
          ]

          {mutations, []}
        end
    end

    error =
      assert_raise UndeclaredMutationError, fn ->
        UndeclaredDetach.handle_event(%Tick{}, world)
      end

    assert error.message =~ inspect(Velocity)
    assert error.message =~ inspect(UndeclaredDetach)
  end

  test "every component in a single mutation must be declared by the query", %{world: world} do
    defmodule MixedComponents do
      use Spearmint.EventHandler,
        event: Tick,
        query_vector: Vectors.frozen(),
        handler_function: fn [id], _world ->
          mutation =
            Mutation.target(id)
            |> Mutation.build([
              Mutation.attach(%Velocity{}),
              Mutation.detach(Frozen)
            ])

          {[mutation], []}
        end
    end

    assert_raise UndeclaredMutationError, fn -> MixedComponents.handle_event(%Tick{}, world) end
  end

  test "an event-only handler requires no components and returns no mutations or events", %{
    world: world
  } do
    assert EventOnly.components() == []
    assert EventOnly.handle_event(%Tick{}, world) == {[], []}
  end

  test "an unrelated event is rejected before querying the world", %{world: world} do
    assert_raise FunctionClauseError, fn -> Advance.handle_event(%Reset{}, world) end
  end

  test "the handler and its projected world include each queried component once" do
    assert Enum.sort(Pairs.components()) == Enum.sort([Position, Frozen])
    assert Enum.sort(Pairs.World.components()) == Enum.sort([Position, Frozen])
    assert Enum.sort(Advance.components()) == Enum.sort([Position, Frozen, Velocity])
    assert Enum.sort(Advance.World.components()) == Enum.sort([Position, Frozen, Velocity])
  end

  test "an empty vector skips the callback", %{world: world} do
    defmodule Empty do
      use Spearmint.EventHandler,
        event: Tick,
        query_vector: [],
        handler_function: fn _ids, _world -> raise "unexpected callback" end
    end

    assert Empty.handle_event(%Tick{}, world) == {[], []}
  end

  test "the default callback returns no mutations or events even with matches", %{world: world} do
    defmodule Default do
      use Spearmint.EventHandler,
        event: Tick,
        query_vector: [
          query do
            include(Position)
          end
        ]
    end

    assert Default.handle_event(%Tick{}, world) == {[], []}
  end

  test "a private handler collects mutations and events separately for matching entities", %{
    world: world
  } do
    assert {mutations, events} = Advance.handle_event(%Tick{}, world)
    assert length(mutations) == 4
    assert Enum.sort(events) == [%Advanced{id: "a"}, %Advanced{id: "b"}]

    updated =
      Enum.reduce(mutations, world, fn mutation, acc ->
        Spearmint.Mutation.apply(acc, mutation)
      end)

    assert updated == %{
             world
             | Position => %{
                 "a" => %Position{x: 2},
                 "b" => %Position{x: 3},
                 "c" => %Position{x: 3}
               },
               Velocity => %{"c" => %Velocity{}}
           }
  end

  test "an empty result in any query eliminates all combinations", %{world: world} do
    assert Pairs.handle_event(%Reset{}, %{world | Frozen => %{}}) == {[], []}
  end

  test "each ordered combination gets only its own entities and queried components", %{
    world: world
  } do
    world = %{world | Frozen => %{"b" => %Frozen{}, "c" => %Frozen{}}}
    assert {[], results} = Pairs.handle_event(%Reset{}, world)

    expected = for left <- ["a", "b", "c"], right <- ["b", "c"], do: [left, right]
    assert results |> Enum.map(& &1.ids) |> Enum.sort() == expected

    for result <- results do
      assert %Pair{ids: ids, projected: projected} = result

      assert projected == %Pairs.World{
               Position => world |> Map.fetch!(Position) |> Map.take(ids),
               Frozen => world |> Map.fetch!(Frozen) |> Map.take(ids)
             }
    end
  end
end
