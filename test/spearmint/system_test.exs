defmodule Spearmint.SystemTest.Vectors do
  @moduledoc false
  use Spearmint.Query

  alias Spearmint.SystemTest.Frozen
  alias Spearmint.SystemTest.Position
  alias Spearmint.SystemTest.Velocity

  defmacro moving do
    quote do
      [
        query do
          include(Position)
          include(Velocity)
          exclude(Frozen)
        end
      ]
    end
  end
end

defmodule Spearmint.SystemTest do
  use ExUnit.Case, async: true
  use Spearmint.Mutation
  use Spearmint.Query

  alias Spearmint.Event.Tick

  require Spearmint.SystemTest.Vectors, as: Vectors

  defmodule Reset do
    defstruct []
  end

  defmodule Position do
    defstruct [:x]
  end

  defmodule Velocity do
    defstruct []
  end

  defmodule Frozen do
    defstruct []
  end

  defmodule MovementTickHandler do
    use Spearmint.EventHandler,
      event: Tick,
      query_vector: Vectors.moving(),
      handler_function: &handle_tick/2

    defp handle_tick([id], _world) do
      {[
         mutation do
           target(id)
           detach(Velocity)
         end
       ], []}
    end
  end

  defmodule Target do
    use Spearmint.World, components: [Position, Velocity, Frozen], fresh: fn -> "new" end
  end

  defp apply_mutations(world, mutations) do
    Enum.reduce(mutations, world, fn mutation, acc ->
      Spearmint.Mutation.apply(acc, mutation)
    end)
  end

  setup do
    world =
      struct!(Target, %{
        Position => %{"a" => %Position{x: 1}, "b" => %Position{x: 2}, "c" => %Position{x: 3}},
        Velocity => %{"a" => %Velocity{}, "d" => %Velocity{}},
        Frozen => %{"c" => %Frozen{}}
      })

    %{world: world}
  end

  test "a system with no triggers reports an empty trigger list" do
    {:module, system, _bytecode, _result} =
      defmodule Default do
        use Spearmint.System
      end

    assert system.triggers() == []
  end

  test "each event runs only its own queries and handler", %{world: world} do
    defmodule DispatchTickHandler do
      use Spearmint.EventHandler,
        event: Tick,
        query_vector: [
          query do
            include(Frozen)
          end
        ],
        handler_function: fn [id], _world ->
          {[
             mutation do
               target(id)
               detach(Frozen)
             end
           ], []}
        end
    end

    defmodule DispatchResetHandler do
      use Spearmint.EventHandler,
        event: Reset,
        query_vector: [
          query do
            include(Velocity)
          end
        ],
        handler_function: fn [id], _world ->
          {[
             mutation do
               target(id)
               detach(Velocity)
             end
           ], []}
        end
    end

    {:module, system, _bytecode, _result} =
      defmodule Dispatch do
        use Spearmint.System, event_handlers: [DispatchTickHandler, DispatchResetHandler]
      end

    assert {[tick], []} = system.handle_event(%Tick{}, world)
    assert Spearmint.Mutation.apply(world, tick) == %{world | Frozen => %{}}

    assert {reset, []} = system.handle_event(%Reset{}, world)
    assert length(reset) == 2
    assert apply_mutations(world, reset) == %{world | Velocity => %{}}
  end

  test "a shared query vector macro works with a private handler", %{world: world} do
    {:module, system, _bytecode, _result} =
      defmodule Movement do
        use Spearmint.System, event_handlers: [MovementTickHandler]
      end

    velocities = world |> Map.fetch!(Velocity) |> Map.put("c", %Velocity{})
    world = %{world | Velocity => velocities}
    assert Enum.sort(system.components()) == Enum.sort([Position, Velocity, Frozen])
    expected = %{world | Velocity => Map.delete(velocities, "a")}
    assert {[mutation], []} = system.handle_event(%Tick{}, world)
    assert Spearmint.Mutation.apply(world, mutation) == expected
  end

  test "an empty query vector never invokes the callback", %{world: world} do
    defmodule EmptyTickHandler do
      use Spearmint.EventHandler,
        event: Tick,
        query_vector: [],
        handler_function: fn _ids, _world -> raise "unexpected callback" end
    end

    {:module, system, _bytecode, _result} =
      defmodule Empty do
        use Spearmint.System, event_handlers: [EmptyTickHandler]
      end

    assert system.handle_event(%Tick{}, world) == {[], []}
  end

  test "the generated world includes each referenced component once", %{world: world} do
    defmodule ComponentsTickHandler do
      use Spearmint.EventHandler,
        event: Tick,
        query_vector: [
          query do
            include(Position)
            exclude(Frozen)
          end,
          query do
            include(Position)
            anyway(Velocity)
          end
        ],
        handler_function: fn _ids, _world -> {[], []} end
    end

    {:module, system, _bytecode, _result} =
      defmodule Components do
        use Spearmint.System, event_handlers: [ComponentsTickHandler]
      end

    micro_world = Module.safe_concat(system, World)
    assert Enum.sort(micro_world.components()) == Enum.sort([Position, Frozen, Velocity])
    assert system.handle_event(%Tick{}, world) == {[], []}
  end

  test "each matching entity gets only its own queried components", %{world: world} do
    defmodule ProjectionTickHandler do
      use Spearmint.EventHandler,
        event: Tick,
        query_vector: [
          query do
            include(Position)
            exclude(Frozen)
          end
        ],
        handler_function: fn [id], projected ->
          position = projected |> Map.fetch!(Position) |> Map.fetch!(id)

          assert Map.from_struct(projected) == %{
                   Position => %{id => position},
                   Frozen => %{}
                 }

          {[
             mutation do
               target(id)
               attach(%Position{x: position.x + 1})
             end
           ], []}
        end
    end

    {:module, system, _bytecode, _result} =
      defmodule Projection do
        use Spearmint.System, event_handlers: [ProjectionTickHandler]
      end

    assert {mutations, []} = system.handle_event(%Tick{}, world)
    assert length(mutations) == 2

    assert apply_mutations(world, mutations) == %{
             world
             | Position => %{
                 "a" => %Position{x: 2},
                 "b" => %Position{x: 3},
                 "c" => %Position{x: 3}
               }
           }
  end

  test "returns ordered mutations for the same target", %{world: world} do
    defmodule ThawTickHandler do
      use Spearmint.EventHandler,
        event: Tick,
        query_vector: [
          query do
            include(Frozen)
            anyway(Position)
            anyway(Velocity)
          end
        ],
        handler_function: fn [id], _world ->
          {[
             mutation do
               target(id)
               attach(%Velocity{})
               detach(Position)
               attach(%Position{x: 4})
               detach(Frozen)
             end
           ], []}
        end
    end

    {:module, system, _bytecode, _result} =
      defmodule Thaw do
        use Spearmint.System, event_handlers: [ThawTickHandler]
      end

    assert {[mutation], []} = system.handle_event(%Tick{}, world)

    assert Spearmint.Mutation.apply(world, mutation) == %{
             world
             | Frozen => %{},
               Position => world |> Map.fetch!(Position) |> Map.put("c", %Position{x: 4}),
               Velocity => world |> Map.fetch!(Velocity) |> Map.put("c", %Velocity{})
           }
  end

  test "fresh attaches all components in the block to the same new entity", %{world: world} do
    defmodule SpawnTickHandler do
      use Spearmint.EventHandler,
        event: Tick,
        query_vector: [
          query do
            include(Frozen)
            anyway(Position)
            anyway(Velocity)
          end
        ],
        handler_function: fn [_id], _world ->
          {[
             mutation do
               fresh()
               attach(%Position{x: 5})
               attach(%Velocity{})
             end
           ], []}
        end
    end

    {:module, system, _bytecode, _result} =
      defmodule Spawn do
        use Spearmint.System, event_handlers: [SpawnTickHandler]
      end

    assert {[mutation], []} = system.handle_event(%Tick{}, world)

    assert Spearmint.Mutation.apply(world, mutation) == %{
             world
             | Position => world |> Map.fetch!(Position) |> Map.put("new", %Position{x: 5}),
               Velocity => world |> Map.fetch!(Velocity) |> Map.put("new", %Velocity{})
           }
  end

  test "returns both mutations for each ordered combination", %{world: world} do
    defmodule PairsTickHandler do
      use Spearmint.EventHandler,
        event: Tick,
        query_vector: [
          query do
            include(Position)
            exclude(Frozen)
          end,
          query do
            include(Velocity)
          end
        ],
        handler_function: fn [left, right], _world ->
          pair = left <> ":" <> right

          {[
             mutation do
               target(pair)
               attach(%Frozen{})
             end,
             mutation do
               target(pair)
               attach(%Velocity{})
             end
           ], []}
        end
    end

    {:module, system, _bytecode, _result} =
      defmodule Pairs do
        use Spearmint.System, event_handlers: [PairsTickHandler]
      end

    pairs = ["a:a", "a:d", "b:a", "b:d"]

    expected = %{
      world
      | Frozen => Map.new(["c" | pairs], &{&1, %Frozen{}}),
        Velocity => Map.new(["a", "d" | pairs], &{&1, %Velocity{}})
    }

    assert {mutations, []} = system.handle_event(%Tick{}, world)
    assert length(mutations) == 8
    assert apply_mutations(world, mutations) == expected
  end

  test "one empty domain prevents all callbacks", %{world: world} do
    defmodule NoMatchesTickHandler do
      use Spearmint.EventHandler,
        event: Tick,
        query_vector: [
          query do
            include(Position)
          end,
          query do
            include(Velocity)
          end
        ],
        handler_function: fn _ids, _world -> raise "unexpected callback" end
    end

    {:module, system, _bytecode, _result} =
      defmodule NoMatches do
        use Spearmint.System, event_handlers: [NoMatchesTickHandler]
      end

    empty = %{world | Velocity => %{}}
    assert system.handle_event(%Tick{}, empty) == {[], []}
  end
end
