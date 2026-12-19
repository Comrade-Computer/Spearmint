# Copyright (C) 2026 Aaron Schmidlkofer

defmodule Spearmint.World do
  @moduledoc """
  A `Spearmint.World` struct holds all of the state for a world.
  """
  @type t(component) :: %{
          required(component) => %{
            optional(Spearmint.Entity.t()) => %{required(:__struct__) => component}
          },
          optional(atom()) => term()
        }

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

    access_component_ast = fn component ->
      {{:., [], [{:world, [if_undefined: :raise], nil}, component]}, [no_parens: true], []}
    end

    project_ast =
      if Enum.empty?(components) do
        # Compile time optimization for empty queries.
        # There's not really a good reason to do this other than to be a base case.
        quote do
          def project(var!(_world), var!(_domain_list)) do
            %__MODULE__{}
          end
        end
      else
        component_projections =
          components
          |> Enum.map(fn component ->
            quote do
              {unquote(component),
               unquote(access_component_ast.(component)) |> Map.take(var!(domain_list))}
            end
          end)

        quote do
          def project(var!(world), var!(domain_list)) do
            struct(__MODULE__, Map.new(unquote(component_projections)))
          end
        end
      end

    quote do
      @type t :: %__MODULE__{
              unquote_splicing(entries)
            }

      @enforce_keys unquote(components)
      defstruct @enforce_keys ++ []

      def components, do: unquote(components)

      unquote(project_ast)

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
