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

  test "apply uses the selected entity for every mutation and returns the final world", %{
    world: world
  } do
    mutations = [
      Mutation.target("target"),
      Mutation.attach(%Position{x: 2}),
      Mutation.detach(Frozen)
    ]

    assert Mutation.apply(world, mutations) == %{
             world
             | Position => %{"other" => %Position{x: 1}, "target" => %Position{x: 2}},
               Frozen => %{}
           }
  end

  test "attach inserts and replaces only the targeted component", %{world: world} do
    updated = Mutation.attach(%Position{x: 2}).("target", world)

    assert updated == %{
             world
             | Position => %{"other" => %Position{x: 1}, "target" => %Position{x: 2}}
           }

    replaced = Mutation.attach(%Position{x: 3}).("target", updated)
    assert replaced == put_in(updated, [Access.key!(Position), "target"], %Position{x: 3})
  end

  describe "attach/1 on an existing component" do
    setup %{world: world} do
      position = %Position{x: 4, y: 7}
      world = put_in(world, [Access.key!(Position), "target"], position)
      %{world: world, position: position}
    end

    test "a fresh struct resets omitted fields to their defaults", %{world: world} do
      updated = Mutation.attach(%Position{x: 9}).("target", world)
      assert Map.fetch!(updated, Position)["target"] == %Position{x: 9, y: 0}
    end

    test "a struct update preserves fields copied from the existing component", %{
      world: world,
      position: position
    } do
      updated = Mutation.attach(%{position | y: -2}).("target", world)
      assert Map.fetch!(updated, Position)["target"] == %Position{x: 4, y: -2}
    end

    test "successive overrides keep only the last state and leave other data intact", %{
      world: world
    } do
      first = Mutation.attach(%Position{x: 10, y: 20}).("target", world)
      updated = Mutation.attach(%Position{}).("target", first)
      assert updated == put_in(world, [Access.key!(Position), "target"], %Position{})
    end
  end

  test "detach removes only the targeted instance and tolerates a missing instance", %{
    world: world
  } do
    detach = Mutation.detach(Position)
    expected = %{world | Position => %{}}

    assert detach.("other", world) == expected
    assert detach.("other", expected) == expected
    assert detach.("target", world) == world
  end
end
