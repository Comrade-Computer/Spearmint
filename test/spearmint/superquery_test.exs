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

  setup do
    components = %{
      Position => Map.new(1..4, fn id -> {id, %Position{x: id * 10}} end),
      Velocity => Map.new([1, 2, 3, 5], fn id -> {id, %Velocity{dx: -id}} end),
      Frozen => %{2 => %Frozen{}},
      Health => %{1 => %Health{hp: 75}, 4 => %Health{hp: 90}}
    }

    %{target: %Target{components: components}}
  end

  test "an empty query returns an empty domain and world even with live entities", %{
    target: target
  } do
    result = Phi.execute(target)
    assert result.domain == MapSet.new()
    assert result.world == %Phi.World{components: %{}}
  end

  test "an anyway-only query includes all live entities, even those without Health", %{
    target: target
  } do
    result = OptionalHealth.execute(target)
    assert result.domain == MapSet.new(1..5)

    assert result.world == %OptionalHealth.World{
             components: %{Health => target.components[Health]}
           }
  end

  test "an empty query on an empty world returns an empty domain and world" do
    assert Phi.execute(%Spearmint.World.Phi{components: %{}}) ==
             %Phi.Result{domain: MapSet.new(), world: %Phi.World{components: %{}}}
  end

  test "the domain is the intersection of all required components", %{target: target} do
    assert Movement.execute(target).domain == MapSet.new([1, 2, 3])
  end

  test "excluded entities are removed and the excluded component map is empty", %{target: target} do
    result = ActiveMovement.execute(target)
    assert result.domain == MapSet.new([1, 3])
    assert %ActiveMovement.World{components: components} = result.world
    assert Map.fetch!(components, Frozen) == %{}
  end

  test "optional components retain only matching instances without narrowing the domain", %{
    target: target
  } do
    result = ActiveMovement.execute(target)
    assert result.domain == MapSet.new([1, 3])
    assert %ActiveMovement.World{components: components} = result.world
    assert components[Health] == %{1 => %Health{hp: 75}}
  end

  test "an empty domain preserves every queried component as an empty map", %{target: target} do
    target = put_in(target.components[Velocity], %{})
    result = ActiveMovement.execute(target)
    assert result.domain == MapSet.new()

    assert result.world == %ActiveMovement.World{
             components: %{Position => %{}, Velocity => %{}, Frozen => %{}, Health => %{}}
           }
  end

  test "the projected world contains only queried components restricted to the domain", %{
    target: target
  } do
    assert Movement.execute(target).world == %Movement.World{
             components: %{
               Position => Map.take(target.components[Position], [1, 2, 3]),
               Velocity => Map.take(target.components[Velocity], [1, 2, 3])
             }
           }
  end
end
