defmodule Spearmint.SuperQuery do
  @moduledoc """
  A SuperQuery works like a cross between a query and a query vector.
  It gathers all of the relevant components, filters their instances to only include the relevant entities, and produces an isolated world.
  """

  defmacro __using__(opts) do
    include =
      opts |> Keyword.get(:include, []) |> Enum.map(&Macro.expand(&1, __CALLER__)) |> Enum.uniq()

    exclude =
      opts |> Keyword.get(:exclude, []) |> Enum.map(&Macro.expand(&1, __CALLER__)) |> Enum.uniq()

    anyway =
      opts |> Keyword.get(:anyway, []) |> Enum.map(&Macro.expand(&1, __CALLER__)) |> Enum.uniq()

    all_components = (include ++ exclude ++ anyway) |> Enum.uniq()

    calculate_domain_ast =
      cond do
        Enum.empty?(all_components) ->
          # Compile time optimization for empty queries.
          # There's not really a good reason to do this other than to be a base case.
          quote do
            defp calculate_domain(var!(_world)) do
              MapSet.new()
            end
          end

        true ->
          component_map_variables =
            Map.new(all_components, fn component ->
              {component, Macro.unique_var(:component_map, __MODULE__)}
            end)

          map_variable_bindings =
            Enum.map(component_map_variables, fn {component, variable_ast} ->
              quote do
                unquote(variable_ast) = Map.fetch!(var!(world).components, unquote(component))
              end
            end)

          {initial_domain, include_filters} =
            case include do
              [] ->
                # Fallback for when no include are declared
                domain = quote do: var!(id) <- Spearmint.World.LiveEntities.get(var!(world))
                {domain, []}

              [first | rest] ->
                first_var = Map.fetch!(component_map_variables, first)
                domain = quote do: {var!(id), _} <- unquote(first_var)

                filters =
                  rest
                  |> Enum.map(fn component ->
                    component_map_variable = Map.fetch!(component_map_variables, component)
                    quote do: Map.has_key?(unquote(component_map_variable), var!(id))
                  end)

                {domain, filters}
            end

          exclude_filters =
            exclude
            |> Enum.map(fn component ->
              component_map_variable = Map.fetch!(component_map_variables, component)

              quote do
                not Map.has_key?(unquote(component_map_variable), var!(id))
              end
            end)

          quote do
            defp calculate_domain(var!(world)) do
              unquote_splicing(map_variable_bindings)

              for unquote_splicing([initial_domain] ++ include_filters ++ exclude_filters),
                into: MapSet.new() do
                var!(id)
              end
            end
          end
      end

    project_world_ast =
      cond do
        Enum.empty?(all_components) ->
          # Compile time optimization for empty queries.
          # There's not really a good reason to do this other than to be a base case.
          quote do
            defp project_world(var!(_world), var!(_domain_list)) do
              struct(__MODULE__.World, components: %{})
            end
          end

        true ->
          component_projections =
            all_components
            |> Enum.map(fn component ->
              quote do
                {unquote(component),
                 Map.fetch!(var!(world).components, unquote(component))
                 |> Map.take(var!(domain_list))}
              end
            end)

          quote do
            defp project_world(var!(world), var!(domain_list)) do
              struct(__MODULE__.World, components: Map.new(unquote(component_projections)))
            end
          end
      end

    quote do
      defmodule World do
        use Spearmint.World, components: unquote(all_components)
      end

      defmodule Result do
        @type t() :: %__MODULE__{
                domain: MapSet.t(Spearmint.Entity.t()),
                world: World.t()
              }

        @enforce_keys [:domain, :world]
        defstruct @enforce_keys ++ []
      end

      unquote(calculate_domain_ast)
      unquote(project_world_ast)

      def execute(target_world) do
        domain = calculate_domain(target_world)

        %Result{
          domain: domain,
          world: project_world(target_world, domain |> MapSet.to_list())
        }
      end
    end
  end
end
