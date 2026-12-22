defmodule Spearmint.QueryTest do
  use ExUnit.Case, async: true

  alias Spearmint.Query
  alias Spearmint.Query.IntermediateResult
  alias Spearmint.World.LiveEntities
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
      domain: LiveEntities.get(target),
      target_world: target
    }
  end

  describe "execute/2" do
    test "passes the target world and all live entities to the function and returns its domain" do
      world = populated_world()
      matches = MapSet.new(["still", "wind"])

      filter = fn %IntermediateResult{target_world: ^world, domain: domain} = initial ->
        assert domain == MapSet.new(["moving", "still", "ice", "wind"])
        %{initial | domain: matches}
      end

      assert Query.execute(filter, world) == matches
    end

    test "returns the final domain after all composed filters run" do
      {_components, filter} =
        Query.compose([Query.include(Position), Query.include(Velocity), Query.exclude(Frozen)])

      assert Query.execute(filter, populated_world()) == MapSet.new(["moving"])
    end

    test "returns an empty domain when no live entities match" do
      {_components, filter} = Query.compose([Query.include(Frozen), Query.exclude(Position)])
      assert Query.execute(filter, populated_world()) == MapSet.new()
    end

    test "returns an empty domain for an empty world" do
      world = struct!(Target, %{Position => %{}, Velocity => %{}, Frozen => %{}})
      {_components, filter} = Query.exclude(Frozen)
      assert Query.execute(filter, world) == MapSet.new()
    end
  end

  describe "macro expansion" do
    test "each filter exposes independently evaluable component and function expressions" do
      for expression <- [
            quote(do: Query.include(Position)),
            quote(do: Query.exclude(Position)),
            quote(do: Query.anyway(Position))
          ] do
        assert {components_ast, function_ast} = Macro.expand(expression, __ENV__)
        {components, _bindings} = Code.eval_quoted(components_ast, [], __ENV__)
        {filter, _bindings} = Code.eval_quoted(function_ast, [], __ENV__)

        assert components == [Position]
        assert is_function(filter, 1)
      end
    end

    test "base_compose combines the two expressions when given already expanded tuples" do
      left = quote(do: Query.include(Position)) |> Macro.expand(__ENV__)
      right = quote(do: Query.exclude(Frozen)) |> Macro.expand(__ENV__)
      expression = quote(do: Query.base_compose(unquote(left), unquote(right)))

      assert {components_ast, function_ast} = Macro.expand(expression, __ENV__)
      {components, _bindings} = Code.eval_quoted(components_ast, [], __ENV__)
      {filter, _bindings} = Code.eval_quoted(function_ast, [], __ENV__)
      initial = initial_result(populated_world())

      assert components == [Position, Frozen]
      assert filter.(initial) == %{initial | domain: MapSet.new(["moving", "still"])}
    end
  end

  # Compile each caller expression inside its test so expansion errors stay local.
  defp evaluate_query(expression) do
    {query, _bindings} = Code.eval_quoted(expression, [], __ENV__)
    query
  end

  describe "compose/1" do
    test "an empty list preserves the incoming result" do
      initial = initial_result(populated_world())
      {components, filter} = Query.compose([])

      assert components == []
      assert filter.(initial) == initial
    end

    test "a single filter applies to the incoming domain" do
      initial = %{initial_result(populated_world()) | domain: MapSet.new(["still", "wind"])}
      {components, filter} = Query.compose([Query.include(Position)])

      assert components == [Position]
      assert filter.(initial) == %{initial | domain: MapSet.new(["still"])}
    end

    test "tracks components in first-seen order and applies every filter" do
      initial = initial_result(populated_world())

      {components, filter} =
        Query.compose([
          Query.include(Position),
          Query.anyway(Frozen),
          Query.anyway(Velocity),
          Query.exclude(Frozen)
        ])

      assert components == [Position, Frozen, Velocity]
      assert filter.(initial) == %{initial | domain: MapSet.new(["moving", "still"])}
    end
  end

  describe "base_compose/2" do
    setup do
      %{initial: initial_result(populated_world())}
    end

    test "tracks all referenced components, including exclusions" do
      expression =
        quote do
          Query.include(Position)
          |> Query.base_compose(Query.exclude(Frozen))
          |> Query.base_compose(Query.anyway(Velocity))
        end

      {components, filter} = evaluate_query(expression)
      assert components == [Position, Frozen, Velocity]
      assert is_function(filter, 1)
    end

    test "deduplicates repeated components in the query" do
      expression = quote(do: Query.anyway(Frozen) |> Query.base_compose(Query.anyway(Frozen)))
      {components, _filter} = evaluate_query(expression)
      assert components == [Frozen]
    end

    test "including and excluding the same component leaves no matches", %{initial: initial} do
      expression =
        quote(do: Query.include(Position) |> Query.base_compose(Query.exclude(Position)))

      {_components, filter} = evaluate_query(expression)
      assert filter.(initial) == %{initial | domain: MapSet.new()}
    end

    test "optional components do not restrict matches from include and exclude", %{
      initial: initial
    } do
      expression =
        quote do
          Query.include(Position)
          |> Query.base_compose(Query.anyway(Velocity))
          |> Query.base_compose(Query.exclude(Frozen))
        end

      {_components, filter} = evaluate_query(expression)
      assert filter.(initial) == %{initial | domain: MapSet.new(["moving", "still"])}
    end

    test "required components intersect before frozen entities are removed", %{initial: initial} do
      expression =
        quote do
          Query.include(Position)
          |> Query.base_compose(Query.include(Velocity))
          |> Query.base_compose(Query.exclude(Frozen))
        end

      {_components, filter} = evaluate_query(expression)
      assert filter.(initial) == %{initial | domain: MapSet.new(["moving"])}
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

    test "include rejects a runtime variable" do
      assert_raise ArgumentError, ~r/component struct module.*runtime_component/, fn ->
        quote(do: Query.include(runtime_component)) |> Macro.expand(__ENV__)
      end
    end

    test "exclude rejects a non-module literal" do
      assert_raise ArgumentError, ~r/component struct module.*42/, fn ->
        quote(do: Query.exclude(42)) |> Macro.expand(__ENV__)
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

    test "anyway rejects a module without a struct" do
      assert_raise ArgumentError, ~r/Enum/, fn ->
        quote(do: Query.anyway(Enum)) |> Macro.expand(__ENV__)
      end
    end
  end

  describe "individual filters" do
    setup do
      target = populated_world()

      previous = %IntermediateResult{
        domain: MapSet.new(["moving", "still", "ice"]),
        target_world: target
      }

      %{previous: previous}
    end

    test "include on an empty world has no matches" do
      initial =
        initial_result(struct!(Target, %{Position => %{}, Velocity => %{}, Frozen => %{}}))

      {_components, filter} = Query.include(Position)
      assert filter.(initial) == initial
    end

    test "include keeps only matching entities already in the domain", %{previous: previous} do
      {components, filter} = Query.include(Velocity)

      assert components == [Velocity]

      assert filter.(previous) == %{
               previous
               | domain: MapSet.new(["moving", "ice"])
             }
    end

    test "exclude removes matching entities from the domain", %{previous: previous} do
      {components, filter} = Query.exclude(Frozen)
      assert components == [Frozen]
      assert filter.(previous) == %{previous | domain: MapSet.new(["moving", "still"])}
    end

    test "anyway stores the component on the query and preserves the result", %{
      previous: previous
    } do
      {components, filter} = Query.anyway(Velocity)
      assert components == [Velocity]
      assert filter.(previous) == previous
    end

    test "anyway preserves an empty domain", %{previous: previous} do
      empty = %{previous | domain: MapSet.new()}
      {_components, filter} = Query.anyway(Frozen)
      assert filter.(empty) == empty
    end
  end
end
