defmodule Spearmint.World do
  @moduledoc """
  A `Spearmint.World` struct holds all of the state for a world.
  """

  defprotocol LiveEntities do
    @moduledoc """
    Returns the set of entity IDs that have at least one component in a world.
    """

    @spec get(t()) :: MapSet.t(Spearmint.Entity.t())
    def get(target_world)
  end

  defprotocol Fresh do
    @moduledoc """
    Supplies a new entity ID for a world.

    Worlds defined with `Spearmint.World` implement this protocol when given
    a zero-argument function through the `:fresh` option.
    """

    @spec get(t()) :: Spearmint.Entity.t()
    def get(target_world)
  end

  @spec __using__(keyword()) :: Macro.t()
  defmacro __using__(opts) do
    components =
      opts
      |> Keyword.get(:components, [])
      |> Enum.map(&Macro.expand(&1, __CALLER__))

    fresh = opts |> Keyword.get(:fresh, nil)

    fresh_ast =
      case fresh do
        nil ->
          nil

        _defined ->
          quote do
            defimpl Spearmint.World.Fresh, for: unquote(__CALLER__.module) do
              def get(%unquote(__CALLER__.module){} = state) do
                unquote(fresh).()
              end
            end
          end
      end

    entries =
      for mod <- components do
        value_ast = quote do: %{Spearmint.Entity.t() => %unquote(mod){}}
        {mod, value_ast}
      end

    quote do
      @type t :: %__MODULE__{
              unquote_splicing(entries)
            }

      @enforce_keys unquote(components)
      defstruct @enforce_keys ++ []

      def components, do: unquote(components)

      defimpl Spearmint.World.LiveEntities, for: unquote(__CALLER__.module) do
        def get(%unquote(__CALLER__.module){} = state) do
          state
          |> Map.from_struct()
          |> Map.values()
          |> Enum.map(&Map.keys/1)
          |> List.flatten()
          |> MapSet.new()
        end
      end

      unquote(fresh_ast)
    end
  end
end
