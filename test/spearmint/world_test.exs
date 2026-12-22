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

defmodule Spearmint.WorldProjectionTest do
  use ExUnit.Case, async: false

  alias Spearmint.WorldTest.Frozen
  alias Spearmint.WorldTest.Position

  test "project/2 warns at compile time when the source world lacks Frozen" do
    # Compile both worlds and the caller together so the checker sees project/2's inferred types.
    modules =
      quote do
        defmodule Spearmint.WorldTest.InvalidProjection do
          defmodule Source do
            use Spearmint.World, components: [Position]
          end

          defmodule Target do
            use Spearmint.World, components: [Position, Frozen]
          end

          def project do
            source = %__MODULE__.Source{Position => %{"a" => %Position{}}}
            __MODULE__.Target.project(source, ["a"])
          end
        end
      end

    # Mix disables signature inference during tests. This setting is VM-wide.
    previous = Code.get_compiler_option(:infer_signatures)
    on_exit(fn -> Code.put_compiler_option(:infer_signatures, previous) end)
    Code.put_compiler_option(:infer_signatures, true)

    {_modules, diagnostics} = Code.with_diagnostics(fn -> Code.compile_quoted(modules) end)

    assert Enum.any?(diagnostics, fn diagnostic ->
             diagnostic.severity == :warning and
               diagnostic.message =~ "incompatible types" and
               diagnostic.message =~ "Target.project/2" and
               diagnostic.message =~ "Frozen"
           end)
  end
end
