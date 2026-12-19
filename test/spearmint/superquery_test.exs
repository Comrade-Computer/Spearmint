defmodule Spearmint.SuperQueryTest do
  use ExUnit.Case, async: true

  alias Spearmint.SuperQuery.Phi

  defmodule Position do
    defstruct x: 0
  end

  defmodule Velocity do
    defstruct dx: 0
  end

  defmodule Frozen do
    defstruct []
  end

  defmodule Health do
    defstruct hp: 0
  end

  defmodule Target do
    use Spearmint.World, components: [Position, Velocity, Frozen, Health]
  end

  defmodule OptionalHealth do
    use Spearmint.SuperQuery, anyway: [Health]
  end

  defmodule Movement do
    use Spearmint.SuperQuery, include: [Position, Velocity]
  end

  defmodule ActiveMovement do
    use Spearmint.SuperQuery, include: [Position, Velocity], exclude: [Frozen], anyway: [Health]
  end

  defp populated_world do
    struct!(Target, %{
      Position => Map.new(1..4, fn id -> {id, %Position{x: id * 10}} end),
      Velocity => Map.new([1, 2, 3, 5], fn id -> {id, %Velocity{dx: -id}} end),
      Frozen => %{2 => %Frozen{}},
      Health => %{1 => %Health{hp: 75}, 4 => %Health{hp: 90}}
    })
  end

  test "an empty query returns an empty domain and world even with live entities" do
    target = populated_world()
    result = Phi.execute(target)
    assert result.domain == MapSet.new()
    assert result.world == struct!(Phi.World, [])
  end

  test "an anyway-only query includes all live entities, even those without Health" do
    target = populated_world()
    result = OptionalHealth.execute(target)
    assert result.domain == MapSet.new(1..5)

    assert result.world == struct!(OptionalHealth.World, %{Health => Map.fetch!(target, Health)})
  end

  test "an empty query on an empty world returns an empty domain and world" do
    target = struct!(Spearmint.World.Phi, [])

    assert Phi.execute(target) ==
             %Phi.Result{domain: MapSet.new(), world: struct!(Phi.World, [])}
  end

  test "the domain is the intersection of all required components" do
    target = populated_world()
    assert Movement.execute(target).domain == MapSet.new([1, 2, 3])
  end

  test "excluded entities are removed and the excluded component map is empty" do
    target = populated_world()
    result = ActiveMovement.execute(target)
    assert result.domain == MapSet.new([1, 3])
    assert %ActiveMovement.World{} = result.world
    assert Map.fetch!(result.world, Frozen) == %{}
  end

  test "optional components retain only matching instances without narrowing the domain" do
    target = populated_world()
    result = ActiveMovement.execute(target)
    assert result.domain == MapSet.new([1, 3])
    assert %ActiveMovement.World{} = result.world
    assert Map.fetch!(result.world, Health) == %{1 => %Health{hp: 75}}
  end

  test "an empty domain preserves every queried component as an empty map" do
    target = Map.replace!(populated_world(), Velocity, %{})
    result = ActiveMovement.execute(target)
    assert result.domain == MapSet.new()

    assert result.world ==
             struct!(ActiveMovement.World, %{
               Position => %{},
               Velocity => %{},
               Frozen => %{},
               Health => %{}
             })
  end

  test "the projected world contains only queried components restricted to the domain" do
    target = populated_world()

    assert Movement.execute(target).world ==
             struct!(Movement.World, %{
               Position => target |> Map.fetch!(Position) |> Map.take([1, 2, 3]),
               Velocity => target |> Map.fetch!(Velocity) |> Map.take([1, 2, 3])
             })
  end
end
