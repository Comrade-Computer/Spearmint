defmodule Spearmint.QueryTest do
  use ExUnit.Case, async: true

  alias Spearmint.Query
  alias Spearmint.Query.{IntermediateResult, Result}
  require Spearmint.Query

  defmodule Position do
    defstruct []
  end

  defmodule Velocity do
    defstruct []
  end

  defmodule Frozen do
    defstruct []
  end

  defmodule Target do
    use Spearmint.World, components: [Position, Velocity, Frozen]
  end

  setup do
    target = %Target{
      components: %{
        Position => %{"moving" => %Position{}, "still" => %Position{}, "ice" => %Position{}},
        Velocity => %{"moving" => %Velocity{}, "ice" => %Velocity{}, "wind" => %Velocity{}},
        Frozen => %{"ice" => %Frozen{}}
      }
    }

    %{target: target}
  end

  describe "apply/2" do
    test "rejects an empty query at compile time" do
      assert_raise FunctionClauseError, fn ->
        Macro.expand(quote(do: Query.apply(target, [])), __ENV__)
      end
    end

    test "evaluates the target world exactly once", %{target: target} do
      fetch_world = fn ->
        send(self(), :world_fetched)
        target
      end

      Query.apply(fetch_world.(), [Query.include(Position)])

      assert_received :world_fetched
      refute_received :world_fetched
    end

    test "a nonempty query on an empty world has no matches" do
      target = %Target{components: %{Position => %{}, Velocity => %{}, Frozen => %{}}}
      result = Query.apply(target, [Query.include(Position)])
      assert result == %Result{domain: MapSet.new(), used_components: MapSet.new([Position])}
    end

    test "optional components are reported once without restricting the domain", %{target: target} do
      result = Query.apply(target, [Query.anyway(Frozen), Query.anyway(Frozen)])
      assert result.domain == MapSet.new(["moving", "still", "ice", "wind"])
      assert result.used_components == MapSet.new([Frozen])
    end

    test "an exclusion-only query keeps all other live entities", %{target: target} do
      assert Query.apply(target, [Query.exclude(Frozen)]) == %Result{
               domain: MapSet.new(["moving", "still", "wind"]),
               used_components: MapSet.new()
             }
    end

    test "including and excluding the same component leaves no matches", %{target: target} do
      result = Query.apply(target, [Query.include(Position), Query.exclude(Position)])
      assert result == %Result{domain: MapSet.new(), used_components: MapSet.new([Position])}
    end

    test "reordering filters preserves the domain and used components", %{target: target} do
      forward =
        Query.apply(target, [
          Query.include(Position),
          Query.exclude(Frozen),
          Query.anyway(Velocity)
        ])

      reverse =
        Query.apply(target, [
          Query.anyway(Velocity),
          Query.exclude(Frozen),
          Query.include(Position)
        ])

      assert forward == reverse
      assert forward.domain == MapSet.new(["moving", "still"])
      assert forward.used_components == MapSet.new([Position, Velocity])
    end

    test "required components intersect before frozen entities are removed", %{target: target} do
      result =
        Query.apply(target, [
          Query.include(Position),
          Query.include(Velocity),
          Query.exclude(Frozen)
        ])

      assert result == %Result{
               domain: MapSet.new(["moving"]),
               used_components: MapSet.new([Position, Velocity])
             }
    end
  end

  describe "compile-time component validation" do
    test "include rejects a nonexistent module" do
      assert_raise ArgumentError, ~r/MissingComponent/, fn ->
        Macro.expand(quote(do: Query.include(Spearmint.QueryTest.MissingComponent)), __ENV__)
      end
    end

    test "exclude rejects a module without a struct" do
      assert_raise ArgumentError, ~r/Enum/, fn ->
        Macro.expand(quote(do: Query.exclude(Enum)), __ENV__)
      end
    end

    test "anyway rejects a runtime variable" do
      assert_raise ArgumentError, ~r/component struct module.*runtime_component/, fn ->
        Macro.expand(quote(do: Query.anyway(runtime_component)), __ENV__)
      end
    end

    test "anyway rejects a non-module literal" do
      assert_raise ArgumentError, ~r/component struct module.*42/, fn ->
        Macro.expand(quote(do: Query.anyway(42)), __ENV__)
      end
    end
  end

  describe "individual filters" do
    setup %{target: target} do
      previous = %IntermediateResult{
        domain: MapSet.new(["moving", "still", "ice"]),
        used_components: [Position],
        target_world: target
      }

      %{previous: previous}
    end

    test "include keeps only matching entities already in the domain", %{previous: previous} do
      include = Query.include(Velocity)

      assert include.(previous) == %{
               previous
               | domain: MapSet.new(["moving", "ice"]),
                 used_components: [Velocity, Position]
             }
    end

    test "exclude removes matches without adding a used component", %{previous: previous} do
      exclude = Query.exclude(Frozen)
      assert exclude.(previous) == %{previous | domain: MapSet.new(["moving", "still"])}
    end

    test "anyway records a component without changing the domain or world", %{previous: previous} do
      optional = Query.anyway(Velocity)
      assert optional.(previous) == %{previous | used_components: [Velocity, Position]}
    end

    test "anyway preserves an empty domain", %{previous: previous} do
      empty = %{previous | domain: MapSet.new()}
      optional = Query.anyway(Frozen)
      assert optional.(empty) == %{empty | used_components: [Frozen, Position]}
    end
  end
end
