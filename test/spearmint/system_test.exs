defmodule Spearmint.SystemTest do
  use ExUnit.Case, async: true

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

  setup do
    world =
      struct!(Target, %{
        Position => %{"a" => %Position{x: 1}, "b" => %Position{x: 2}, "c" => %Position{x: 3}},
        Velocity => %{"a" => %Velocity{}, "d" => %Velocity{}},
        Frozen => %{"c" => %Frozen{}}
      })

    %{world: world}
  end

  test "the default system returns the unchanged world", %{world: world} do
    {:module, system, _, _} =
      defmodule Default do
        use Spearmint.System
      end

    assert system.execute(world) == world
  end

  test "an empty query vector never invokes the callback", %{world: world} do
    {:module, system, _, _} =
      defmodule Empty do
        use Spearmint.System,
          query_vector: [],
          function: fn _, _ -> raise "unexpected callback" end
      end

    assert system.execute(world) == world
  end

  test "the generated world includes each referenced component once", %{world: world} do
    {:module, system, _, _} =
      defmodule Components do
        require Spearmint.Query, as: Query

        use Spearmint.System,
          query_vector: [
            Query.compose(Query.include(Position), Query.exclude(Frozen)),
            Query.compose(Query.include(Position), Query.anyway(Velocity))
          ],
          function: fn _, _ -> [] end
      end

    micro_world = Module.concat(system, World)
    assert Enum.sort(micro_world.components()) == Enum.sort([Position, Frozen, Velocity])
    assert system.execute(world) == world
  end

  test "each matching entity gets only its own queried components", %{world: world} do
    {:module, system, _, _} =
      defmodule Projection do
        require Spearmint.Query, as: Query
        require Spearmint.Mutation, as: Mutation
        import ExUnit.Assertions

        use Spearmint.System,
          query_vector: [Query.compose(Query.include(Position), Query.exclude(Frozen))],
          function: fn [id], projected ->
            position = Map.fetch!(Map.fetch!(projected, Position), id)
            assert Map.from_struct(projected) == %{Position => %{id => position}, Frozen => %{}}

            [[Mutation.target(id), Mutation.attach(%Position{x: position.x + 1})]]
          end
      end

    assert system.execute(world) == %{
             world
             | Position => %{
                 "a" => %Position{x: 2},
                 "b" => %Position{x: 3},
                 "c" => %Position{x: 3}
               }
           }
  end

  test "applies each mutation in order to the same target", %{world: world} do
    {:module, system, _, _} =
      defmodule Thaw do
        require Spearmint.Query, as: Query
        require Spearmint.Mutation, as: Mutation

        use Spearmint.System,
          query_vector: [Query.include(Frozen)],
          function: fn [id], _ ->
            [
              [
                Mutation.target(id),
                Mutation.attach(%Velocity{}),
                Mutation.detach(Position),
                Mutation.attach(%Position{x: 4}),
                Mutation.detach(Frozen)
              ]
            ]
          end
      end

    assert system.execute(world) == %{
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
          query_vector: [Query.include(Frozen)],
          function: fn [_id], _ ->
            [[Mutation.fresh(), Mutation.attach(%Position{x: 5}), Mutation.attach(%Velocity{})]]
          end
      end

    assert system.execute(world) == %{
             world
             | Position => Map.put(Map.fetch!(world, Position), "new", %Position{x: 5}),
               Velocity => Map.put(Map.fetch!(world, Velocity), "new", %Velocity{})
           }
  end

  test "applies both mutation lists for each ordered combination", %{world: world} do
    {:module, system, _, _} =
      defmodule Pairs do
        require Spearmint.Query, as: Query
        require Spearmint.Mutation, as: Mutation

        use Spearmint.System,
          query_vector: [
            Query.compose(Query.include(Position), Query.exclude(Frozen)),
            Query.include(Velocity)
          ],
          function: fn [left, right], _ ->
            pair = left <> ":" <> right

            [
              [Mutation.target(pair), Mutation.attach(%Frozen{})],
              [Mutation.target(pair), Mutation.attach(%Velocity{})]
            ]
          end
      end

    pairs = ["a:a", "a:d", "b:a", "b:d"]

    expected = %{
      world
      | Frozen => Map.new(["c" | pairs], &{&1, %Frozen{}}),
        Velocity => Map.new(["a", "d" | pairs], &{&1, %Velocity{}})
    }

    assert system.execute(world) == expected
  end

  test "one empty domain prevents all callbacks", %{world: world} do
    {:module, system, _, _} =
      defmodule NoMatches do
        require Spearmint.Query, as: Query

        use Spearmint.System,
          query_vector: [Query.include(Position), Query.include(Velocity)],
          function: fn _, _ -> raise "unexpected callback" end
      end

    empty = %{world | Velocity => %{}}
    assert system.execute(empty) == empty
  end
end
