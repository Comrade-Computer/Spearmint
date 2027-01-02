defmodule Spearmint.SystemTest.Vectors do
  @moduledoc false
  use Spearmint.Query

  alias Spearmint.SystemTest.Frozen
  alias Spearmint.SystemTest.Position
  alias Spearmint.SystemTest.Velocity

  defmacro moving do
    quote do
      [query(include: Position, include: Velocity, exclude: Frozen)]
    end
  end
end

defmodule Spearmint.SystemTest do
  use ExUnit.Case, async: true

  alias Spearmint.Event.Tick
  alias Spearmint.Exception.DuplicateHandlerError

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

  defmodule Target do
    use Spearmint.World, components: [Position, Velocity, Frozen], fresh: fn -> "new" end
  end

  defmodule Components do
    use Spearmint.System

    system(
      event_handlers: [
        handler(event: Tick, query_vector: [query(include: Position, exclude: Frozen)]),
        handler(event: Reset, query_vector: [query(include: Position, anyway: Velocity)])
      ]
    )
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

  test "use Spearmint.System imports helpers without defining a system" do
    defmodule HelpersOnly do
      use Spearmint.System

      def tick_handler, do: handler(event: Tick)
    end

    assert {Tick, [], [], _, []} = HelpersOnly.tick_handler()
    refute function_exported?(HelpersOnly, :triggers, 0)
    refute function_exported?(HelpersOnly, :emissions_map, 0)
  end

  test "a system with no handlers declares no triggers or emissions" do
    defmodule Default do
      use Spearmint.System

      system([])
    end

    assert Default.triggers() == []
    assert Default.emissions_map() == %{}
  end

  test "the system reports the events each trigger can emit" do
    defmodule Notifications do
      use Spearmint.System

      system(
        event_handlers: [
          handler(event: Tick, emits: [Reset]),
          handler(event: Reset)
        ]
      )
    end

    assert Notifications.triggers() == [Tick, Reset]
    assert Notifications.emissions_map() == %{Tick => [Reset], Reset => []}
  end

  test "duplicate triggers identify the event and system at compile time" do
    error =
      assert_raise DuplicateHandlerError, fn ->
        defmodule Duplicate do
          use Spearmint.System

          system(event_handlers: [handler(event: Tick), handler(event: Tick)])
        end
      end

    assert error.message =~ inspect(Tick)
    assert error.message =~ inspect(__MODULE__.Duplicate)
  end

  test "each event runs only its own queries and handler", %{world: world} do
    defmodule Dispatch do
      use Spearmint.System

      system(
        event_handlers: [
          handler(
            event: Tick,
            query_vector: [query(include: Frozen)],
            handler_function: fn [id], _world ->
              {[
                 mutation do
                   target(id)
                   detach(Frozen)
                 end
               ], []}
            end
          ),
          handler(
            event: Reset,
            query_vector: [query(include: Velocity)],
            handler_function: fn [id], _world ->
              {[
                 mutation do
                   target(id)
                   detach(Velocity)
                 end
               ], []}
            end
          )
        ]
      )
    end

    assert {[tick], []} = Dispatch.handle_event(%Tick{}, world)
    assert Spearmint.Mutation.apply(world, tick) == %{world | Frozen => %{}}

    assert {reset, []} = Dispatch.handle_event(%Reset{}, world)
    assert length(reset) == 2
    assert apply_mutations(world, reset) == %{world | Velocity => %{}}
  end

  test "a shared query vector macro works with a private handler", %{world: world} do
    defmodule Movement do
      require Spearmint.SystemTest.Vectors, as: Vectors

      use Spearmint.System

      system(
        event_handlers: [
          handler(
            event: Tick,
            query_vector: Vectors.moving(),
            handler_function: &handle_tick/2
          )
        ]
      )

      defp handle_tick([id], _world) do
        {[
           mutation do
             target(id)
             detach(Velocity)
           end
         ], []}
      end
    end

    velocities = world |> Map.fetch!(Velocity) |> Map.put("c", %Velocity{})
    world = %{world | Velocity => velocities}
    assert Enum.sort(Movement.components()) == Enum.sort([Position, Velocity, Frozen])
    expected = %{world | Velocity => Map.delete(velocities, "a")}
    assert {[mutation], []} = Movement.handle_event(%Tick{}, world)
    assert Spearmint.Mutation.apply(world, mutation) == expected
  end

  test "an empty query vector never invokes the callback", %{world: world} do
    defmodule Empty do
      use Spearmint.System

      system(
        event_handlers: [
          handler(
            event: Tick,
            query_vector: [],
            handler_function: fn _ids, _world -> raise "unexpected callback" end
          )
        ]
      )
    end

    assert Empty.handle_event(%Tick{}, world) == {[], []}
  end

  test "the system and its world deduplicate components across handlers", %{world: world} do
    expected = Enum.sort([Position, Frozen, Velocity])
    assert Enum.sort(Components.components()) == expected
    assert Enum.sort(Components.World.components()) == expected
    assert Components.handle_event(%Tick{}, world) == {[], []}
  end

  test "each matching entity gets only its own queried components", %{world: world} do
    defmodule Projection do
      use Spearmint.System

      system(
        event_handlers: [
          handler(
            event: Tick,
            query_vector: [query(include: Position, exclude: Frozen)],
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
          )
        ]
      )
    end

    assert {mutations, []} = Projection.handle_event(%Tick{}, world)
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
    defmodule Thaw do
      use Spearmint.System

      system(
        event_handlers: [
          handler(
            event: Tick,
            query_vector: [query(include: Frozen, anyway: Position, anyway: Velocity)],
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
          )
        ]
      )
    end

    assert {[mutation], []} = Thaw.handle_event(%Tick{}, world)

    assert Spearmint.Mutation.apply(world, mutation) == %{
             world
             | Frozen => %{},
               Position => world |> Map.fetch!(Position) |> Map.put("c", %Position{x: 4}),
               Velocity => world |> Map.fetch!(Velocity) |> Map.put("c", %Velocity{})
           }
  end

  test "fresh attaches all components in the block to the same new entity", %{world: world} do
    defmodule Spawn do
      use Spearmint.System

      system(
        event_handlers: [
          handler(
            event: Tick,
            query_vector: [query(include: Frozen, anyway: Position, anyway: Velocity)],
            handler_function: fn [_id], _world ->
              {[
                 mutation do
                   fresh()
                   attach(%Position{x: 5})
                   attach(%Velocity{})
                 end
               ], []}
            end
          )
        ]
      )
    end

    assert {[mutation], []} = Spawn.handle_event(%Tick{}, world)

    assert Spearmint.Mutation.apply(world, mutation) == %{
             world
             | Position => world |> Map.fetch!(Position) |> Map.put("new", %Position{x: 5}),
               Velocity => world |> Map.fetch!(Velocity) |> Map.put("new", %Velocity{})
           }
  end

  test "returns both mutations for each ordered combination", %{world: world} do
    defmodule Pairs do
      use Spearmint.System

      system(
        event_handlers: [
          handler(
            event: Tick,
            query_vector: [
              query(include: Position, exclude: Frozen),
              query(include: Velocity)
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
          )
        ]
      )
    end

    pairs = ["a:a", "a:d", "b:a", "b:d"]

    expected = %{
      world
      | Frozen => Map.new(["c" | pairs], &{&1, %Frozen{}}),
        Velocity => Map.new(["a", "d" | pairs], &{&1, %Velocity{}})
    }

    assert {mutations, []} = Pairs.handle_event(%Tick{}, world)
    assert length(mutations) == 8
    assert apply_mutations(world, mutations) == expected
  end

  test "one empty domain prevents all callbacks", %{world: world} do
    defmodule NoMatches do
      use Spearmint.System

      system(
        event_handlers: [
          handler(
            event: Tick,
            query_vector: [
              query(include: Position),
              query(include: Velocity)
            ],
            handler_function: fn _ids, _world -> raise "unexpected callback" end
          )
        ]
      )
    end

    empty = %{world | Velocity => %{}}
    assert NoMatches.handle_event(%Tick{}, empty) == {[], []}
  end
end
