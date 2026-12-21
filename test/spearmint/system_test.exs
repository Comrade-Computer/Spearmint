defmodule Spearmint.SystemTest do
  use ExUnit.Case, async: true

  alias Spearmint.Event.Tick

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

  defmodule Vectors do
    defmacro moving do
      quote do
        [
          Spearmint.Query.compose([
            Spearmint.Query.include(Position),
            Spearmint.Query.include(Velocity),
            Spearmint.Query.exclude(Frozen)
          ])
        ]
      end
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
    {:module, system, _, _} =
      defmodule Default do
        use Spearmint.System, triggers: []
      end

    assert system.triggers() == []
  end

  test "each event runs only its own queries and handler", %{world: world} do
    {:module, system, _, _} =
      defmodule Dispatch do
        require Spearmint.Query, as: Query
        require Spearmint.Mutation, as: Mutation

        use Spearmint.System,
          triggers: [
            {Tick,
             {[Query.include(Frozen)],
              fn [id], _ ->
                [Mutation.build(Mutation.target(id), [Mutation.detach(Frozen)])]
              end}},
            {Reset,
             {[Query.include(Velocity)],
              fn [id], _ ->
                [Mutation.build(Mutation.target(id), [Mutation.detach(Velocity)])]
              end}}
          ]
      end

    assert [tick] = system.handle_trigger(%Tick{}, world)
    assert Spearmint.Mutation.apply(world, tick) == %{world | Frozen => %{}}

    reset = system.handle_trigger(%Reset{}, world)
    assert length(reset) == 2
    assert apply_mutations(world, reset) == %{world | Velocity => %{}}
  end

  test "a shared query vector macro works with a private handler", %{world: world} do
    {:module, system, _, _} =
      defmodule Movement do
        require Vectors
        require Spearmint.Query
        require Spearmint.Mutation, as: Mutation

        use Spearmint.System, triggers: [{Tick, {Vectors.moving(), &handle_tick/2}}]

        defp handle_tick([id], _world) do
          [Mutation.build(Mutation.target(id), [Mutation.detach(Velocity)])]
        end
      end

    velocities = Map.put(Map.fetch!(world, Velocity), "c", %Velocity{})
    world = %{world | Velocity => velocities}
    assert Enum.sort(system.components()) == Enum.sort([Position, Velocity, Frozen])
    expected = %{world | Velocity => Map.delete(velocities, "a")}
    assert [mutation] = system.handle_trigger(%Tick{}, world)
    assert Spearmint.Mutation.apply(world, mutation) == expected
  end

  test "an empty query vector never invokes the callback", %{world: world} do
    {:module, system, _, _} =
      defmodule Empty do
        use Spearmint.System,
          triggers: [{Tick, {[], fn _, _ -> raise "unexpected callback" end}}]
      end

    assert system.handle_trigger(%Tick{}, world) == []
  end

  test "the generated world includes each referenced component once", %{world: world} do
    {:module, system, _, _} =
      defmodule Components do
        require Spearmint.Query, as: Query

        use Spearmint.System,
          triggers: [
            {Tick,
             {[
                Query.compose([Query.include(Position), Query.exclude(Frozen)]),
                Query.base_compose(Query.include(Position), Query.anyway(Velocity))
              ], fn _, _ -> [] end}}
          ]
      end

    micro_world = Module.concat(system, World)
    assert Enum.sort(micro_world.components()) == Enum.sort([Position, Frozen, Velocity])
    assert system.handle_trigger(%Tick{}, world) == []
  end

  test "each matching entity gets only its own queried components", %{world: world} do
    {:module, system, _, _} =
      defmodule Projection do
        require Spearmint.Query, as: Query
        require Spearmint.Mutation, as: Mutation
        import ExUnit.Assertions

        use Spearmint.System,
          triggers: [
            {Tick,
             {[Query.compose([Query.include(Position), Query.exclude(Frozen)])],
              fn [id], projected ->
                position = Map.fetch!(Map.fetch!(projected, Position), id)

                assert Map.from_struct(projected) == %{
                         Position => %{id => position},
                         Frozen => %{}
                       }

                [
                  Mutation.build(Mutation.target(id), [
                    Mutation.attach(%Position{x: position.x + 1})
                  ])
                ]
              end}}
          ]
      end

    mutations = system.handle_trigger(%Tick{}, world)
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
    {:module, system, _, _} =
      defmodule Thaw do
        require Spearmint.Query, as: Query
        require Spearmint.Mutation, as: Mutation

        use Spearmint.System,
          triggers: [
            {Tick,
             {[Query.include(Frozen)],
              fn [id], _ ->
                [
                  Mutation.build(Mutation.target(id), [
                    Mutation.attach(%Velocity{}),
                    Mutation.detach(Position),
                    Mutation.attach(%Position{x: 4}),
                    Mutation.detach(Frozen)
                  ])
                ]
              end}}
          ]
      end

    assert [mutation] = system.handle_trigger(%Tick{}, world)

    assert Spearmint.Mutation.apply(world, mutation) == %{
             world
             | Frozen => %{},
               Position => Map.put(Map.fetch!(world, Position), "c", %Position{x: 4}),
               Velocity => Map.put(Map.fetch!(world, Velocity), "c", %Velocity{})
           }
  end

  test "fresh attaches all components in one list to the new entity", %{world: world} do
    {:module, system, _, _} =
      defmodule Spawn do
        require Spearmint.Query, as: Query
        require Spearmint.Mutation, as: Mutation

        use Spearmint.System,
          triggers: [
            {Tick,
             {[Query.include(Frozen)],
              fn [_id], _ ->
                [
                  Mutation.build(Mutation.fresh(), [
                    Mutation.attach(%Position{x: 5}),
                    Mutation.attach(%Velocity{})
                  ])
                ]
              end}}
          ]
      end

    assert [mutation] = system.handle_trigger(%Tick{}, world)

    assert Spearmint.Mutation.apply(world, mutation) == %{
             world
             | Position => Map.put(Map.fetch!(world, Position), "new", %Position{x: 5}),
               Velocity => Map.put(Map.fetch!(world, Velocity), "new", %Velocity{})
           }
  end

  test "returns both mutations for each ordered combination", %{world: world} do
    {:module, system, _, _} =
      defmodule Pairs do
        require Spearmint.Query, as: Query
        require Spearmint.Mutation, as: Mutation

        use Spearmint.System,
          triggers: [
            {Tick,
             {[
                Query.compose([Query.include(Position), Query.exclude(Frozen)]),
                Query.include(Velocity)
              ],
              fn [left, right], _ ->
                pair = left <> ":" <> right

                [
                  Mutation.build(Mutation.target(pair), [Mutation.attach(%Frozen{})]),
                  Mutation.build(Mutation.target(pair), [Mutation.attach(%Velocity{})])
                ]
              end}}
          ]
      end

    pairs = ["a:a", "a:d", "b:a", "b:d"]

    expected = %{
      world
      | Frozen => Map.new(["c" | pairs], &{&1, %Frozen{}}),
        Velocity => Map.new(["a", "d" | pairs], &{&1, %Velocity{}})
    }

    mutations = system.handle_trigger(%Tick{}, world)
    assert length(mutations) == 8
    assert apply_mutations(world, mutations) == expected
  end

  test "one empty domain prevents all callbacks", %{world: world} do
    {:module, system, _, _} =
      defmodule NoMatches do
        require Spearmint.Query, as: Query

        use Spearmint.System,
          triggers: [
            {Tick,
             {[Query.include(Position), Query.include(Velocity)],
              fn _, _ -> raise "unexpected callback" end}}
          ]
      end

    empty = %{world | Velocity => %{}}
    assert system.handle_trigger(%Tick{}, empty) == []
  end
end
