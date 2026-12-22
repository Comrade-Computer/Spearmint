defmodule Spearmint.MutationTest do
  use ExUnit.Case, async: true

  alias Spearmint.Mutation
  require Spearmint.Mutation

  defmodule Position do
    defstruct x: 0, y: 0
  end

  defmodule Frozen do
    defstruct []
  end

  defmodule Velocity do
    defstruct []
  end

  defmodule TestWorld do
    use Spearmint.World, components: [Position, Frozen]
  end

  setup do
    world = %TestWorld{
      Position => %{"other" => %Position{x: 1}},
      Frozen => %{"target" => %Frozen{}}
    }

    %{world: world}
  end

  defp for_target(operation) do
    Mutation.target("target") |> Mutation.build([operation])
  end

  test "apply rejects an unsupported component before selecting a target", %{world: world} do
    mutation = %Mutation{
      components: [Position, Velocity],
      target_function: fn _world -> flunk("unexpected target selection") end,
      mutation_function: fn _id, _world -> flunk("unexpected mutation") end
    }

    error =
      assert_raise Spearmint.Exception.InvalidMutationError, fn ->
        Mutation.apply(world, mutation)
      end

    assert error.message =~ inspect(Velocity)
  end

  test "apply uses the selected entity for every mutation and returns the final world", %{
    world: world
  } do
    mutation =
      Mutation.target("target")
      |> Mutation.build([
        Mutation.attach(%Position{x: 2}),
        Mutation.detach(Frozen)
      ])

    assert %Mutation{components: components} = mutation
    assert MapSet.new(components) == MapSet.new([Position, Frozen])

    assert Mutation.apply(world, mutation) == %{
             world
             | Position => %{"other" => %Position{x: 1}, "target" => %Position{x: 2}},
               Frozen => %{}
           }
  end

  test "attach inserts and replaces only the targeted component", %{world: world} do
    updated = Mutation.apply(world, for_target(Mutation.attach(%Position{x: 2})))

    assert updated == %{
             world
             | Position => %{"other" => %Position{x: 1}, "target" => %Position{x: 2}}
           }

    replaced = Mutation.apply(updated, for_target(Mutation.attach(%Position{x: 3})))
    assert replaced == put_in(updated, [Access.key!(Position), "target"], %Position{x: 3})
  end

  describe "attach/1 on an existing component" do
    setup %{world: world} do
      position = %Position{x: 4, y: 7}
      world = put_in(world, [Access.key!(Position), "target"], position)
      %{world: world, position: position}
    end

    test "a fresh struct resets omitted fields to their defaults", %{world: world} do
      updated = Mutation.apply(world, for_target(Mutation.attach(%Position{x: 9})))
      assert Map.fetch!(updated, Position)["target"] == %Position{x: 9, y: 0}
    end

    test "a struct update preserves fields copied from the existing component", %{
      world: world,
      position: %Position{} = position
    } do
      updated = Mutation.apply(world, for_target(Mutation.attach(%Position{position | y: -2})))
      assert Map.fetch!(updated, Position)["target"] == %Position{x: 4, y: -2}
    end

    test "successive overrides keep only the last state and leave other data intact", %{
      world: world
    } do
      first = Mutation.apply(world, for_target(Mutation.attach(%Position{x: 10, y: 20})))
      updated = Mutation.apply(first, for_target(Mutation.attach(%Position{})))
      assert updated == put_in(world, [Access.key!(Position), "target"], %Position{})
    end
  end

  test "detach removes only the targeted instance and tolerates a missing instance", %{
    world: world
  } do
    detach = Mutation.target("other") |> Mutation.build([Mutation.detach(Position)])
    expected = %{world | Position => %{}}

    assert Mutation.apply(world, detach) == expected
    assert Mutation.apply(expected, detach) == expected
    missing = Mutation.target("target") |> Mutation.build([Mutation.detach(Position)])
    assert Mutation.apply(world, missing) == world
  end
end
