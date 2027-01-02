defmodule Spearmint.MutationTest do
  use ExUnit.Case, async: true
  use Spearmint.Mutation

  alias Spearmint.Mutation

  defmodule Position do
    defstruct x: 0, y: 0
  end

  defmodule Frozen do
    defstruct []
  end

  defmodule Velocity do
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

  defp expand_mutation(body) do
    expression = Code.string_to_quoted!("mutation do\n#{body}\nend")
    Macro.expand(expression, __ENV__)
  end

  defp assert_mutation_error(body, expected) do
    error = assert_raise ArgumentError, fn -> expand_mutation(body) end

    for fragment <- expected do
      assert error.message =~ fragment
    end

    refute error.message =~ ~r/Macro\.Env|__aliases__|__block__/
  end

  describe "compile-time mutation validation" do
    test "allows runtime values for the target and struct fields" do
      expanded = expand_mutation("target(id)\nattach(%Position{x: x})\ndetach(Frozen)")
      {mutation, _bindings} = Code.eval_quoted(expanded, [id: "target", x: 3], __ENV__)
      assert %Mutation{} = mutation
    end

    test "rejects an empty block" do
      assert_mutation_error("", [~r/mutation/i, ~r/empty|target|fresh/i])
    end

    for selector <- ["fresh()", "target(id)"] do
      test "requires an operation after #{selector}" do
        assert_mutation_error(unquote(selector), ["attach", "detach"])
      end
    end

    test "requires an operation in an explicit block containing only a target" do
      # Parsing a single statement normally drops the block wrapper.
      block = {:__block__, [], [quote(do: fresh())]}
      expression = quote do: mutation(do: unquote(block))

      assert_raise ArgumentError,
                   "A mutation requires at least one attach or detach directive after its target.",
                   fn -> Macro.expand(expression, __ENV__) end
    end

    for directive <- ["attach", "detach"] do
      test "rejects bare #{directive} without an argument" do
        assert_mutation_error(unquote("fresh()\n#{directive}"), [
          ~r/unexpected argument/i,
          unquote(directive)
        ])
      end
    end

    for invalid <- ["attach(%Position{})", "detach(Position)", "select(id)", "42"] do
      test "rejects #{invalid} in place of a target selector" do
        assert_mutation_error(unquote(invalid) <> "\ndetach(Frozen)", [
          unquote(hd(String.split(invalid, "("))),
          "target",
          "fresh"
        ])
      end
    end

    for invalid <- ["target(other)", "fresh()", "remove(Position)", "42"] do
      test "rejects #{invalid} in place of an operation" do
        assert_mutation_error("target(id)\n" <> unquote(invalid), [
          unquote(hd(String.split(invalid, "("))),
          "attach",
          "detach"
        ])
      end
    end

    for {name, args, arity} <- [
          {"target", [], 1},
          {"target", ["id", "other"], 1},
          {"fresh", ["id"], 0},
          {"attach", [], 1},
          {"attach", ["%Position{}", "%Frozen{}"], 1},
          {"detach", [], 1},
          {"detach", ["Position", "Frozen"], 1}
        ] do
      call = "#{name}(#{Enum.join(args, ", ")})"

      body =
        if name in ["target", "fresh"], do: "#{call}\ndetach(Position)", else: "fresh()\n#{call}"

      test "reports the expected and actual arity of #{call}" do
        assert_mutation_error(unquote(body), [
          unquote(name),
          ~r/expect\w*\D*#{unquote(arity)}\b/i,
          ~r/(?:got|found|received)\D*#{unquote(length(args))}\b/i
        ])
      end
    end
  end

  describe "compile-time component validation" do
    for argument <- ["Position", "runtime_component", "42", "%{}"] do
      test "attach requires a struct expression instead of #{argument}" do
        assert_mutation_error(unquote("fresh()\nattach(#{argument})"), [
          ~r/struct/i,
          unquote(argument)
        ])
      end
    end

    for argument <- ["%Position{}", "runtime_component", "42"] do
      test "detach requires a struct module instead of #{argument}" do
        assert_mutation_error(unquote("target(id)\ndetach(#{argument})"), [
          ~r/struct module/i,
          unquote(argument)
        ])
      end
    end

    for module <- ["Spearmint.MutationTest.MissingComponent", "Enum"],
        operation <- ["attach(%#{module}{})", "detach(#{module})"] do
      test "rejects #{operation} because the module does not define a struct" do
        assert_mutation_error(unquote("target(id)\n#{operation}"), [unquote(module), ~r/struct/i])
      end
    end
  end

  test "apply rejects an unsupported component before selecting a target", %{world: world} do
    mutation =
      mutation do
        target(flunk("unexpected target selection"))
        detach(Position)
        attach(%Velocity{})
      end

    error =
      assert_raise Spearmint.Exception.InvalidMutationError, fn ->
        Mutation.apply(world, mutation)
      end

    assert error.message =~ inspect(Velocity)
  end

  test "apply uses the selected entity for every mutation and returns the final world", %{
    world: world
  } do
    mutation =
      mutation do
        target("target")
        attach(%Position{x: 2})
        detach(Frozen)
      end

    assert %Mutation{components: components} = mutation
    assert MapSet.new(components) == MapSet.new([Position, Frozen])

    assert Mutation.apply(world, mutation) == %{
             world
             | Position => %{"other" => %Position{x: 1}, "target" => %Position{x: 2}},
               Frozen => %{}
           }
  end

  test "attach inserts and replaces only the targeted component", %{world: world} do
    updated =
      Mutation.apply(
        world,
        mutation do
          target("target")
          attach(%Position{x: 2})
        end
      )

    assert updated == %{
             world
             | Position => %{"other" => %Position{x: 1}, "target" => %Position{x: 2}}
           }

    replaced =
      Mutation.apply(
        updated,
        mutation do
          target("target")
          attach(%Position{x: 3})
        end
      )

    assert replaced == put_in(updated, [Access.key!(Position), "target"], %Position{x: 3})
  end

  describe "attach/1 on an existing component" do
    setup %{world: world} do
      position = %Position{x: 4, y: 7}
      world = put_in(world, [Access.key!(Position), "target"], position)
      %{world: world, position: position}
    end

    test "a fresh struct resets omitted fields to their defaults", %{world: world} do
      updated =
        Mutation.apply(
          world,
          mutation do
            target("target")
            attach(%Position{x: 9})
          end
        )

      assert Map.fetch!(updated, Position)["target"] == %Position{x: 9, y: 0}
    end

    test "a struct update preserves fields copied from the existing component", %{
      world: world,
      position: %Position{} = position
    } do
      updated =
        Mutation.apply(
          world,
          mutation do
            target("target")
            attach(%Position{position | y: -2})
          end
        )

      assert Map.fetch!(updated, Position)["target"] == %Position{x: 4, y: -2}
    end

    test "successive overrides keep only the last state and leave other data intact", %{
      world: world
    } do
      first =
        Mutation.apply(
          world,
          mutation do
            target("target")
            attach(%Position{x: 10, y: 20})
          end
        )

      updated =
        Mutation.apply(
          first,
          mutation do
            target("target")
            attach(%Position{})
          end
        )

      assert updated == put_in(world, [Access.key!(Position), "target"], %Position{})
    end
  end

  test "detach removes only the targeted instance and tolerates a missing instance", %{
    world: world
  } do
    detach =
      mutation do
        target("other")
        detach(Position)
      end

    expected = %{world | Position => %{}}

    assert Mutation.apply(world, detach) == expected
    assert Mutation.apply(expected, detach) == expected

    missing =
      mutation do
        target("target")
        detach(Position)
      end

    assert Mutation.apply(world, missing) == world
  end
end
