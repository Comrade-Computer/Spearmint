defmodule Spearmint.EventHandlerTest do
  use ExUnit.Case, async: true

  alias Spearmint.Event.Tick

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

  defmodule Vectors do
    defmacro movable do
      quote do
        [
          Spearmint.Query.compose([
            Spearmint.Query.include(Position),
            Spearmint.Query.exclude(Frozen)
          ])
        ]
      end
    end
  end

  defmodule EventOnly do
    use Spearmint.EventHandler, event: Tick
  end

  defmodule Advance do
    require Spearmint.Query
    require Spearmint.Mutation, as: Mutation
    require Vectors

    use Spearmint.EventHandler,
      event: Tick,
      query_vector: Vectors.movable(),
      emits: [Advanced],
      handler_function: &advance/2

    defp advance([id], projected) do
      %{Position => %{^id => %Position{x: x}}} = projected

      mutations = [
        [Mutation.target(id), Mutation.attach(%Position{x: x + 1})],
        [Mutation.target(id), Mutation.detach(Velocity)]
      ]

      {mutations, [%Advanced{id: id}]}
    end
  end

  defmodule Pairs do
    require Spearmint.Query, as: Query

    use Spearmint.EventHandler,
      event: Reset,
      query_vector: [
        Query.include(Position),
        Query.compose([Query.include(Position), Query.include(Frozen)])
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
      Velocity => %{"a" => %Velocity{}, "b" => %Velocity{}, "c" => %Velocity{}}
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
    assert Enum.sort(Advance.components()) == Enum.sort([Position, Frozen])
  end

  test "an empty vector skips the callback", %{world: world} do
    defmodule Empty do
      use Spearmint.EventHandler,
        event: Tick,
        query_vector: [],
        handler_function: fn _, _ -> raise "unexpected callback" end
    end

    assert Empty.handle_event(%Tick{}, world) == {[], []}
  end

  test "the default callback returns no mutations or events even with matches", %{world: world} do
    defmodule Default do
      require Spearmint.Query, as: Query

      use Spearmint.EventHandler, event: Tick, query_vector: [Query.include(Position)]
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
    assert Enum.sort(Enum.map(results, & &1.ids)) == expected

    for result <- results do
      assert %Pair{ids: ids, projected: projected} = result

      assert projected == %Pairs.World{
               Position => Map.take(Map.fetch!(world, Position), ids),
               Frozen => Map.take(Map.fetch!(world, Frozen), ids)
             }
    end
  end
end
