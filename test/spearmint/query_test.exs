defmodule Spearmint.QueryTest do
  use ExUnit.Case, async: true
  use Spearmint.Query

  alias Spearmint.Query
  alias Spearmint.Query.IntermediateResult
  alias Spearmint.World.LiveEntities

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
      {_components, filter} = query(include: Position, include: Velocity, exclude: Frozen)

      assert Query.execute(filter, populated_world()) == MapSet.new(["moving"])
    end

    test "returns an empty domain when no live entities match" do
      {_components, filter} = query(include: Frozen, exclude: Position)

      assert Query.execute(filter, populated_world()) == MapSet.new()
    end

    test "returns an empty domain for an empty world" do
      world = struct!(Target, %{Position => %{}, Velocity => %{}, Frozen => %{}})

      {_components, filter} = query(exclude: Frozen)

      assert Query.execute(filter, world) == MapSet.new()
    end
  end

  describe "macro expansion" do
    test "a query exposes independently evaluable component and function expressions" do
      expression =
        quote do
          query(include: Position, exclude: Frozen)
        end

      assert {components_ast, function_ast} = Macro.expand(expression, __ENV__)
      {components, _bindings} = Code.eval_quoted(components_ast, [], __ENV__)
      {filter, _bindings} = Code.eval_quoted(function_ast, [], __ENV__)
      initial = initial_result(populated_world())

      assert components == [Position, Frozen]
      assert filter.(initial) == %{initial | domain: MapSet.new(["moving", "still"])}
    end
  end

  describe "query/1" do
    setup do
      %{initial: initial_result(populated_world())}
    end

    test "repeated exclusions remove entities with either component", %{initial: initial} do
      {components, filter} = query(exclude: Position, exclude: Velocity)

      assert components == [Position, Velocity]
      assert filter.(initial) == %{initial | domain: MapSet.new()}
    end

    test "optional components preserve the incoming result", %{initial: initial} do
      {components, filter} = query(anyway: Position, anyway: Velocity)

      assert components == [Position, Velocity]
      assert filter.(initial) == initial
    end

    test "a required component filter applies to the incoming domain" do
      initial = %{initial_result(populated_world()) | domain: MapSet.new(["still", "wind"])}

      {components, filter} = query(include: Position)

      assert components == [Position]
      assert filter.(initial) == %{initial | domain: MapSet.new(["still"])}
    end

    test "lists included, excluded and optional components in that order", %{initial: initial} do
      {components, filter} = query(anyway: Velocity, exclude: Frozen, include: Position)

      assert components == [Position, Frozen, Velocity]
      assert filter.(initial) == %{initial | domain: MapSet.new(["moving", "still"])}
    end

    test "deduplicates components across options without dropping the exclusion", %{
      initial: initial
    } do
      {components, filter} = query(include: Position, anyway: Frozen, exclude: Frozen)

      assert filter.(initial) == %{initial | domain: MapSet.new(["moving", "still"])}
      assert components == [Position, Frozen]
    end

    test "deduplicates repeated values of the same option" do
      {components, _filter} = query(anyway: Frozen, anyway: Frozen)

      assert components == [Frozen]
    end

    test "including and excluding the same component leaves no matches", %{initial: initial} do
      {_components, filter} = query(include: Position, exclude: Position)

      assert filter.(initial) == %{initial | domain: MapSet.new()}
    end

    test "optional components do not restrict matches from include and exclude", %{
      initial: initial
    } do
      {_components, filter} = query(include: Position, anyway: Velocity, exclude: Frozen)

      assert filter.(initial) == %{initial | domain: MapSet.new(["moving", "still"])}
    end

    test "required components intersect before frozen entities are removed", %{initial: initial} do
      {_components, filter} = query(include: Position, include: Velocity, exclude: Frozen)

      assert filter.(initial) == %{initial | domain: MapSet.new(["moving"])}
    end
  end

  defp expand_query(opts) do
    quote do
      query(unquote(opts))
    end
    |> Macro.expand(__ENV__)
  end

  describe "compile-time option validation" do
    test "rejects a query with no options" do
      assert_raise ArgumentError, ~r/Empty query is not allowed/, fn ->
        expand_query([])
      end
    end

    test "rejects a misspelled option" do
      assert_raise ArgumentError, ~r/includes/, fn ->
        expand_query(includes: Position)
      end
    end

    test "rejects an unexpected option among valid options" do
      assert_raise ArgumentError, ~r/optional/, fn ->
        expand_query(include: Position, optional: Velocity, exclude: Frozen)
      end
    end
  end

  describe "compile-time component validation" do
    test "include rejects a nonexistent module" do
      assert_raise ArgumentError, ~r/MissingComponent/, fn ->
        expand_query(include: Spearmint.QueryTest.MissingComponent)
      end
    end

    for option <- [:include, :exclude, :anyway] do
      test "#{option} rejects a module without a struct" do
        assert_raise ArgumentError, ~r/Enum/, fn ->
          expand_query([{unquote(option), Enum}])
        end
      end

      test "#{option} rejects a runtime variable" do
        assert_raise ArgumentError, ~r/component struct module.*runtime_component/, fn ->
          expand_query([{unquote(option), quote(do: runtime_component)}])
        end
      end

      test "#{option} validates every occurrence of a repeated option" do
        option = unquote(option)

        assert_raise ArgumentError, ~r/component struct module.*42/, fn ->
          expand_query([{option, Position}, {option, 42}])
        end
      end

      test "#{option} expects one component per option" do
        assert_raise ArgumentError, ~r/component struct module/, fn ->
          expand_query([{unquote(option), [Position, Velocity]}])
        end
      end
    end
  end

  describe "single-option queries" do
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

      {_components, filter} = query(include: Position)

      assert filter.(initial) == initial
    end

    test "include keeps only matching entities already in the domain", %{previous: previous} do
      {components, filter} = query(include: Velocity)

      assert components == [Velocity]

      assert filter.(previous) == %{
               previous
               | domain: MapSet.new(["moving", "ice"])
             }
    end

    test "exclude removes matching entities from the domain", %{previous: previous} do
      {components, filter} = query(exclude: Frozen)

      assert components == [Frozen]
      assert filter.(previous) == %{previous | domain: MapSet.new(["moving", "still"])}
    end

    test "anyway stores the component on the query and preserves the result", %{
      previous: previous
    } do
      {components, filter} = query(anyway: Velocity)

      assert components == [Velocity]
      assert filter.(previous) == previous
    end

    test "anyway preserves an empty domain", %{previous: previous} do
      empty = %{previous | domain: MapSet.new()}

      {_components, filter} = query(anyway: Frozen)

      assert filter.(empty) == empty
    end
  end
end
