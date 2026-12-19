defmodule Spearmint.QueryTest do
  use ExUnit.Case, async: true

  alias Spearmint.Query
  alias Spearmint.Query.IntermediateResult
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

  defp populated_world do
    struct!(Target, %{
      Position => %{"moving" => %Position{}, "still" => %Position{}, "ice" => %Position{}},
      Velocity => %{"moving" => %Velocity{}, "ice" => %Velocity{}, "wind" => %Velocity{}},
      Frozen => %{"ice" => %Frozen{}}
    })
  end

  defp initial_result(target) do
    %IntermediateResult{
      domain: Spearmint.World.LiveEntities.get(target),
      used_components: [],
      target_world: target
    }
  end

  describe "compose/2" do
    setup do
      %{initial: initial_result(populated_world())}
    end

    test "tracks all referenced components, including exclusions" do
      query =
        Query.include(Position)
        |> Query.compose(Query.exclude(Frozen))
        |> Query.compose(Query.anyway(Velocity))

      assert %Query{} = query
      assert query.components == MapSet.new([Position, Frozen, Velocity])
      assert is_function(query.function, 1)
    end

    test "deduplicates repeated components in the query" do
      query = Query.compose(Query.anyway(Frozen), Query.anyway(Frozen))
      assert query.components == MapSet.new([Frozen])
    end

    test "including and excluding the same component leaves no matches", %{initial: initial} do
      query = Query.compose(Query.include(Position), Query.exclude(Position))

      assert query.function.(initial) == %{
               initial
               | domain: MapSet.new(),
                 used_components: [Position]
             }
    end

    test "runs filters left to right and records used components in reverse order", %{
      initial: initial
    } do
      query =
        Query.include(Position)
        |> Query.compose(Query.anyway(Velocity))
        |> Query.compose(Query.exclude(Frozen))

      assert query.function.(initial) == %{
               initial
               | domain: MapSet.new(["moving", "still"]),
                 used_components: [Velocity, Position]
             }
    end

    test "required components intersect before frozen entities are removed", %{initial: initial} do
      query =
        Query.include(Position)
        |> Query.compose(Query.include(Velocity))
        |> Query.compose(Query.exclude(Frozen))

      assert query.function.(initial) == %{
               initial
               | domain: MapSet.new(["moving"]),
                 used_components: [Velocity, Position]
             }
    end
  end

  describe "compile-time component validation" do
    test "include rejects a nonexistent module" do
      assert_raise ArgumentError, ~r/MissingComponent/, fn ->
        quote(do: Query.include(Spearmint.QueryTest.MissingComponent)) |> Macro.expand(__ENV__)
      end
    end

    test "exclude rejects a module without a struct" do
      assert_raise ArgumentError, ~r/Enum/, fn ->
        quote(do: Query.exclude(Enum)) |> Macro.expand(__ENV__)
      end
    end

    test "anyway rejects a runtime variable" do
      assert_raise ArgumentError, ~r/component struct module.*runtime_component/, fn ->
        quote(do: Query.anyway(runtime_component)) |> Macro.expand(__ENV__)
      end
    end

    test "anyway rejects a non-module literal" do
      assert_raise ArgumentError, ~r/component struct module.*42/, fn ->
        quote(do: Query.anyway(42)) |> Macro.expand(__ENV__)
      end
    end
  end

  describe "individual filters" do
    setup do
      target = populated_world()

      previous = %IntermediateResult{
        domain: MapSet.new(["moving", "still", "ice"]),
        used_components: [Position],
        target_world: target
      }

      %{previous: previous}
    end

    test "include on an empty world has no matches" do
      initial =
        initial_result(struct!(Target, %{Position => %{}, Velocity => %{}, Frozen => %{}}))

      query = Query.include(Position)
      assert query.function.(initial) == %{initial | used_components: [Position]}
    end

    test "include keeps only matching entities already in the domain", %{previous: previous} do
      include = Query.include(Velocity)
      assert %Query{} = include

      assert include.components == MapSet.new([Velocity])

      assert include.function.(previous) == %{
               previous
               | domain: MapSet.new(["moving", "ice"]),
                 used_components: [Velocity, Position]
             }
    end

    test "exclude removes matches without adding a used component", %{previous: previous} do
      exclude = Query.exclude(Frozen)
      assert %Query{} = exclude
      assert exclude.components == MapSet.new([Frozen])
      assert exclude.function.(previous) == %{previous | domain: MapSet.new(["moving", "still"])}
    end

    test "anyway records a component without changing the domain or world", %{previous: previous} do
      optional = Query.anyway(Velocity)
      assert %Query{} = optional
      assert optional.components == MapSet.new([Velocity])
      assert optional.function.(previous) == %{previous | used_components: [Velocity, Position]}
    end

    test "anyway preserves an empty domain", %{previous: previous} do
      empty = %{previous | domain: MapSet.new()}
      optional = Query.anyway(Frozen)
      assert optional.function.(empty) == %{empty | used_components: [Frozen, Position]}
    end
  end
end
