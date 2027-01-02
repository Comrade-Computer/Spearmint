# Copyright (C) 2026 Aaron Schmidlkofer

defmodule Spearmint.Query do
  @moduledoc """
  Selects entities from a world in the style of Core ECS.
  """

  defmodule IntermediateResult do
    @moduledoc """
    Carries query state from one filter to the next.
    """

    @type t() :: %__MODULE__{
            domain: MapSet.t(Spearmint.Entity.t()),
            target_world: struct()
          }
    @enforce_keys [:domain, :target_world]
    defstruct @enforce_keys
  end

  defp validate_component!(component, caller_env) do
    expanded_component = Macro.expand(component, caller_env)

    if not is_atom(expanded_component) do
      raise ArgumentError,
            "expected a component struct module, got: #{Macro.to_string(component)}"
    end

    Macro.struct_info!(expanded_component, caller_env)
    expanded_component
  end

  defmacro __using__(_opts) do
    quote do
      import unquote(__MODULE__), only: [query: 1]
    end
  end

  defp build_include_function(component) do
    quote do
      fn prev_result ->
        component_map =
          Map.fetch!(prev_result.target_world, unquote(component))

        %IntermediateResult{
          domain:
            prev_result.domain
            |> MapSet.filter(fn entity ->
              Map.has_key?(component_map, entity)
            end),
          target_world: prev_result.target_world
        }
      end
    end
  end

  defp build_exclude_function(component) do
    quote do
      fn prev_result ->
        component_map =
          Map.fetch!(prev_result.target_world, unquote(component))

        %IntermediateResult{
          domain:
            prev_result.domain
            |> MapSet.reject(fn entity ->
              Map.has_key?(component_map, entity)
            end),
          target_world: prev_result.target_world
        }
      end
    end
  end

  defmacro query(opts!) do
    {includes, opts!} = Keyword.pop_values(opts!, :include)

    includes =
      includes |> Macro.expand(__CALLER__) |> Enum.map(&validate_component!(&1, __CALLER__))

    {excludes, opts!} = Keyword.pop_values(opts!, :exclude)

    excludes =
      excludes |> Macro.expand(__CALLER__) |> Enum.map(&validate_component!(&1, __CALLER__))

    {anyways, opts!} = Keyword.pop_values(opts!, :anyway)

    anyways =
      anyways |> Macro.expand(__CALLER__) |> Enum.map(&validate_component!(&1, __CALLER__))

    if not Enum.empty?(opts!) do
      raise ArgumentError,
        message:
          "Unexpected option #{Macro.to_string(Enum.at(opts!, 0))} to query macro. Should only be :include, :exclude, or :anyway."
    end

    if Enum.empty?(includes) and Enum.empty?(excludes) and Enum.empty?(anyways) do
      raise ArgumentError,
        message:
          "Query macro called with no includes, excludes, or anyways. Empty query is not allowed."
    end

    components = (includes ++ excludes ++ anyways) |> Enum.uniq()

    includes_functions = Enum.map(includes, &build_include_function/1)
    excludes_functions = Enum.map(excludes, &build_exclude_function/1)
    functions = includes_functions ++ excludes_functions

    quote do
      {
        unquote(components),
        fn prev_result ->
          Enum.reduce(unquote(functions), prev_result, fn function, acc -> function.(acc) end)
        end
      }
    end
  end

  def execute(query_function, world) do
    %IntermediateResult{
      domain: Spearmint.World.LiveEntities.get(world),
      target_world: world
    }
    |> query_function.()
    |> (fn ir -> ir.domain end).()
  end
end
