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

  test "attach inserts and replaces only the targeted component", %{world: world} do
    target = Mutation.target("target").(world)
    assert {"target", updated} = Mutation.attach(%Position{x: 2}).(target)

    assert updated == %{
             world
             | Position => %{"other" => %Position{x: 1}, "target" => %Position{x: 2}}
           }

    assert {"target", replaced} = Mutation.attach(%Position{x: 3}).({"target", updated})
    assert replaced == put_in(updated, [Access.key!(Position), "target"], %Position{x: 3})
  end

  describe "attach/1 on an existing component" do
    setup %{world: world} do
      position = %Position{x: 4, y: 7}
      world = put_in(world, [Access.key!(Position), "target"], position)
      %{target: Mutation.target("target").(world), position: position}
    end

    test "a fresh struct resets omitted fields to their defaults", %{target: target} do
      assert {"target", updated} = Mutation.attach(%Position{x: 9}).(target)
      assert Map.fetch!(updated, Position)["target"] == %Position{x: 9, y: 0}
    end

    test "a struct update preserves fields copied from the existing component", %{
      target: target,
      position: position
    } do
      assert {"target", updated} = Mutation.attach(%{position | y: -2}).(target)
      assert Map.fetch!(updated, Position)["target"] == %Position{x: 4, y: -2}
    end

    test "successive overrides keep only the last state and leave other data intact", %{
      target: target,
      world: world
    } do
      first = Mutation.attach(%Position{x: 10, y: 20}).(target)
      assert {"target", updated} = Mutation.attach(%Position{}).(first)
      assert updated == put_in(world, [Access.key!(Position), "target"], %Position{})
    end
  end

  test "detach removes only the targeted instance and tolerates a missing instance", %{
    world: world
  } do
    detach = Mutation.detach(Position)
    expected = %{world | Position => %{}}

    assert {"other", ^expected} = detach.({"other", world})
    assert {"other", ^expected} = detach.({"other", expected})
    assert {"target", ^world} = detach.({"target", world})
  end
end
