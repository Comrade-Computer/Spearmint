defmodule Spearmint.WorldTest do
  use ExUnit.Case, async: true
  doctest Spearmint.World

  alias Spearmint.World.{LiveEntities, Phi}

  defmodule Position do
    defstruct x: 0
  end

  defmodule Frozen do
    defstruct []
  end

  defmodule TestWorld do
    use Spearmint.World, components: [Position, Frozen]
  end

  test "components/0 returns the declared component modules" do
    assert TestWorld.components() == [Position, Frozen]
    assert Phi.components() == []
  end

  test "constructing a world requires a components key" do
    assert_raise ArgumentError, ~r/components/, fn -> struct!(TestWorld, []) end
  end

  describe "LiveEntities.get/1" do
    test "Phi has no live entities" do
      assert LiveEntities.get(%Phi{components: %{}}) == MapSet.new()
    end

    test "declared components without instances contribute no entities" do
      world = %TestWorld{components: %{Position => %{}, Frozen => %{}}}
      assert LiveEntities.get(world) == MapSet.new()
    end

    test "includes entities from every component and counts shared entities once" do
      world = %TestWorld{
        components: %{
          Position => %{"a" => %Position{}, "b" => %Position{}},
          Frozen => %{"b" => %Frozen{}, "c" => %Frozen{}}
        }
      }

      assert LiveEntities.get(world) == MapSet.new(["a", "b", "c"])
    end
  end
end
