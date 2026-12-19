defmodule Spearmint.WorldTest do
  use ExUnit.Case, async: true
  doctest Spearmint.World

  alias Spearmint.World.LiveEntities
  alias Spearmint.World.Phi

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

  test "component modules are fields on the world itself" do
    assert struct(TestWorld) |> Map.from_struct() |> Map.keys() |> Enum.sort() ==
             Enum.sort([Position, Frozen])

    assert struct(Phi) |> Map.from_struct() == %{}
  end

  test "constructing a world requires every declared component map" do
    assert_raise ArgumentError, ~r/Frozen/, fn -> struct!(TestWorld, %{Position => %{}}) end
    assert_raise ArgumentError, ~r/Position/, fn -> struct!(TestWorld, %{Frozen => %{}}) end
  end

  describe "LiveEntities.get/1" do
    test "Phi has no live entities" do
      world = struct!(Phi, [])
      assert LiveEntities.get(world) == MapSet.new()
    end

    test "declared components without instances contribute no entities" do
      world = struct!(TestWorld, %{Position => %{}, Frozen => %{}})
      assert LiveEntities.get(world) == MapSet.new()
    end

    test "includes entities from every component and counts shared entities once" do
      world =
        struct!(TestWorld, %{
          Position => %{"a" => %Position{}, "b" => %Position{}},
          Frozen => %{"b" => %Frozen{}, "c" => %Frozen{}}
        })

      assert LiveEntities.get(world) == MapSet.new(["a", "b", "c"])
    end
  end
end
