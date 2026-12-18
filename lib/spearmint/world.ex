defmodule Spearmint.World do
  defprotocol LiveEntities do
    @spec get(t()) :: MapSet.t(Spearmint.Entity.t())
    def get(target_world)
  end

  @moduledoc """
  A `Spearmint.World` struct holds all of the state for a world.
  """
  @spec __using__(keyword()) :: Macro.t()
  defmacro __using__(opts) do
    components =
      opts
      |> Keyword.get(:components, [])
      |> Enum.map(&Macro.expand(&1, __CALLER__))

    entries =
      for mod <- components do
        value_ast = quote do: %{Spearmint.Entity.t() => %unquote(mod){}}
        {mod, value_ast}
      end

    components_ast = {:%{}, [], entries}

    quote do
      @type t :: %__MODULE__{
              components: unquote(components_ast)
            }

      @enforce_keys [:components]
      defstruct @enforce_keys ++ []

      def components(), do: unquote(components)

      defimpl Spearmint.World.LiveEntities, for: unquote(__CALLER__.module) do
        def get(%unquote(__CALLER__.module){} = state) do
          state.components
          |> Map.values()
          |> Enum.map(&Map.keys/1)
          |> List.flatten()
          |> MapSet.new()
        end
      end
    end
  end
end
