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
      {_components, filter} =
        query do
          include(Position)
          include(Velocity)
          exclude(Frozen)
        end

      assert Query.execute(filter, populated_world()) == MapSet.new(["moving"])
    end

    test "returns an empty domain when no live entities match" do
      {_components, filter} =
        query do
          include(Frozen)
          exclude(Position)
        end

      assert Query.execute(filter, populated_world()) == MapSet.new()
    end

    test "returns an empty domain for an empty world" do
      world = struct!(Target, %{Position => %{}, Velocity => %{}, Frozen => %{}})

      {_components, filter} = single_query(quote(do: exclude(Frozen)))

      assert Query.execute(filter, world) == MapSet.new()
    end
  end

  describe "macro expansion" do
    test "query rejects an empty block at compile time" do
      expression =
        quote do
          query do
          end
        end

      assert_raise ArgumentError, fn -> Macro.expand(expression, __ENV__) end
    end

    test "query rejects an unsupported clause at compile time" do
      assert_raise ArgumentError, fn ->
        expand_query(quote(do: includes(Position)))
      end
    end

    for literal <- [42, "Position", :position] do
      test "query rejects the bare literal #{inspect(literal)} at compile time" do
        assert_raise ArgumentError, fn -> expand_query(unquote(literal)) end
      end
    end

    for name <- [:include, :exclude, :anyway],
        args <- [[], [Position, Velocity]] do
      test "query rejects #{name}/#{length(args)} at compile time" do
        assert_raise ArgumentError, fn ->
          expand_query({unquote(name), [], unquote(args)})
        end
      end
    end

    for {name, clause} <- [
          include: quote(do: include(Position)),
          exclude: quote(do: exclude(Position)),
          anyway: quote(do: anyway(Position))
        ] do
      test "query accepts a single #{name} clause" do
        assert {[Position], function_ast} = expand_query(unquote(Macro.escape(clause)))
        {filter, _bindings} = Code.eval_quoted(function_ast, [], __ENV__)
        assert is_function(filter, 1)
      end
    end

    test "a query exposes independently evaluable component and function expressions" do
      expression =
        quote do
          query do
            include(Position)
            exclude(Frozen)
          end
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

    test "optional components preserve the incoming result", %{initial: initial} do
      {components, filter} =
        query do
          anyway(Position)
          anyway(Velocity)
        end

      assert components == [Position, Velocity]
      assert filter.(initial) == initial
    end

    test "a required component filter applies to the incoming domain" do
      initial = %{initial_result(populated_world()) | domain: MapSet.new(["still", "wind"])}

      {components, filter} = single_query(quote(do: include(Position)))

      assert components == [Position]
      assert filter.(initial) == %{initial | domain: MapSet.new(["still"])}
    end

    test "tracks components in first-seen order and applies every filter" do
      initial = initial_result(populated_world())

      {components, filter} =
        query do
          include(Position)
          anyway(Frozen)
          anyway(Velocity)
          exclude(Frozen)
        end

      assert components == [Position, Frozen, Velocity]
      assert filter.(initial) == %{initial | domain: MapSet.new(["moving", "still"])}
    end

    test "tracks all referenced components, including exclusions" do
      {components, filter} =
        query do
          include(Position)
          exclude(Frozen)
          anyway(Velocity)
        end

      assert components == [Position, Frozen, Velocity]
      assert is_function(filter, 1)
    end

    test "deduplicates repeated components in the query" do
      {components, _filter} =
        query do
          anyway(Frozen)
          anyway(Frozen)
        end

      assert components == [Frozen]
    end

    test "including and excluding the same component leaves no matches", %{initial: initial} do
      {_components, filter} =
        query do
          include(Position)
          exclude(Position)
        end

      assert filter.(initial) == %{initial | domain: MapSet.new()}
    end

    test "optional components do not restrict matches from include and exclude", %{
      initial: initial
    } do
      {_components, filter} =
        query do
          include(Position)
          anyway(Velocity)
          exclude(Frozen)
        end

      assert filter.(initial) == %{initial | domain: MapSet.new(["moving", "still"])}
    end

    test "required components intersect before frozen entities are removed", %{initial: initial} do
      {_components, filter} =
        query do
          include(Position)
          include(Velocity)
          exclude(Frozen)
        end

      assert filter.(initial) == %{initial | domain: MapSet.new(["moving"])}
    end
  end

  defp expand_query(clause) do
    quote do
      query do
        unquote(clause)
      end
    end
    |> Macro.expand(__ENV__)
  end

  # Expand single clauses inside each test so a missing macro clause reports a test failure.
  defp single_query(clause) do
    {query, _bindings} = Code.eval_quoted(expand_query(clause), [], __ENV__)
    query
  end

  describe "compile-time component validation" do
    test "include rejects a nonexistent module" do
      assert_raise ArgumentError, ~r/MissingComponent/, fn ->
        expand_query(quote(do: include(Spearmint.QueryTest.MissingComponent)))
      end
    end

    test "exclude rejects a module without a struct" do
      assert_raise ArgumentError, ~r/Enum/, fn ->
        expand_query(quote(do: exclude(Enum)))
      end
    end

    test "include rejects a runtime variable" do
      assert_raise ArgumentError, ~r/component struct module.*runtime_component/, fn ->
        expand_query(quote(do: include(runtime_component)))
      end
    end

    test "exclude rejects a non-module literal" do
      assert_raise ArgumentError, ~r/component struct module.*42/, fn ->
        expand_query(quote(do: exclude(42)))
      end
    end

    test "anyway rejects a runtime variable" do
      assert_raise ArgumentError, ~r/component struct module.*runtime_component/, fn ->
        expand_query(quote(do: anyway(runtime_component)))
      end
    end

    test "anyway rejects a non-module literal" do
      assert_raise ArgumentError, ~r/component struct module.*42/, fn ->
        expand_query(quote(do: anyway(42)))
      end
    end

    test "anyway rejects a module without a struct" do
      assert_raise ArgumentError, ~r/Enum/, fn ->
        expand_query(quote(do: anyway(Enum)))
      end
    end
  end

  describe "single-clause queries" do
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

      {_components, filter} = single_query(quote(do: include(Position)))

      assert filter.(initial) == initial
    end

    test "include keeps only matching entities already in the domain", %{previous: previous} do
      {components, filter} = single_query(quote(do: include(Velocity)))

      assert components == [Velocity]

      assert filter.(previous) == %{
               previous
               | domain: MapSet.new(["moving", "ice"])
             }
    end

    test "exclude removes matching entities from the domain", %{previous: previous} do
      {components, filter} = single_query(quote(do: exclude(Frozen)))

      assert components == [Frozen]
      assert filter.(previous) == %{previous | domain: MapSet.new(["moving", "still"])}
    end

    test "anyway stores the component on the query and preserves the result", %{
      previous: previous
    } do
      {components, filter} = single_query(quote(do: anyway(Velocity)))

      assert components == [Velocity]
      assert filter.(previous) == previous
    end

    test "anyway preserves an empty domain", %{previous: previous} do
      empty = %{previous | domain: MapSet.new()}

      {_components, filter} = single_query(quote(do: anyway(Frozen)))

      assert filter.(empty) == empty
    end
  end
end
