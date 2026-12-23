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

  defmacro __using__(_opts) do
    quote do
      import unquote(__MODULE__), only: [query: 1]
    end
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

  defp compile_element({:include, _metadata, [block]}, caller_env) do
    component = validate_component!(block, caller_env)

    quote do
      {
        [unquote(component)],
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
      }
    end
  end

  defp compile_element({:exclude, _metadata, [block]}, caller_env) do
    component = validate_component!(block, caller_env)

    quote do
      {
        [unquote(component)],
        fn prev_result ->
          component_map =
            Map.fetch!(prev_result.target_world, unquote(component))

          %IntermediateResult{
            domain:
              prev_result.domain
              |> MapSet.filter(fn entity ->
                not Map.has_key?(component_map, entity)
              end),
            target_world: prev_result.target_world
          }
        end
      }
    end
  end

  defp compile_element({:anyway, _metadata, [block]}, caller_env) do
    component = validate_component!(block, caller_env)

    quote do
      {
        [unquote(component)],
        fn prev_result ->
          %IntermediateResult{
            domain: prev_result.domain,
            target_world: prev_result.target_world
          }
        end
      }
    end
  end

  defp compile_element({directive, _metadata, block}, _caller_env)
       when is_list(block) and directive in [:include, :exclude, :anyway] do
    raise ArgumentError,
      message:
        "Incorrect arity to #{Kernel.inspect(directive)}. Expected arity=1 found arity=#{length(block)}"
  end

  defp compile_element({unexpected_component, _metadata, _block}, _caller_env) do
    raise ArgumentError,
      message:
        "Unexpected query directive #{Kernel.inspect(unexpected_component)}. Must be include, exclude, or anyway"
  end

  defp compile_element(unexpected_literal, _caller_env) do
    raise ArgumentError,
      message:
        "Unexpected literal #{Kernel.inspect(unexpected_literal)}. Must be a directive: include, exclude, or anyway"
  end

  defmacro query(do: {:__block__, _metadata, []}) do
    raise ArgumentError,
          "Spearmint.Query.query macro invoked with no queries. Empty list not allowed."
  end

  defmacro query(do: {:__block__, _metadata, queries}) do
    queries = queries |> Enum.map(&compile_element(&1, __CALLER__))
    components = Enum.flat_map(queries, fn query -> elem(query, 0) end) |> Enum.uniq()
    functions = Enum.map(queries, fn query -> elem(query, 1) end)

    quote do
      {
        unquote(components),
        fn prev_result ->
          Enum.reduce(unquote(functions), prev_result, fn function, acc -> function.(acc) end)
        end
      }
    end
  end

  defmacro query(do: query) do
    {components, function} = compile_element(query, __CALLER__)

    quote do
      {
        unquote(components),
        unquote(function)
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
