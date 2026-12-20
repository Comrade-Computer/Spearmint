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

  def execute(query_function, world) do
    %IntermediateResult{
      domain: Spearmint.World.LiveEntities.get(world),
      target_world: world
    }
    |> query_function.()
    |> (fn ir -> ir.domain end).()
  end

  @type query_function :: (IntermediateResult.t() -> IntermediateResult.t())

  defp validate_component!(component, caller_env) do
    expanded_component = Macro.expand(component, caller_env)

    if not is_atom(expanded_component) do
      raise ArgumentError,
            "expected a component struct module, got: #{Macro.to_string(component)}"
    end

    Macro.struct_info!(expanded_component, caller_env)
    expanded_component
  end

  defmacro include(component) do
    expanded_component = validate_component!(component, __CALLER__)

    quote do
      {
        [unquote(expanded_component)],
        fn prev_result ->
          component_map =
            Map.fetch!(prev_result.target_world, unquote(expanded_component))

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

  defmacro exclude(component) do
    expanded_component = validate_component!(component, __CALLER__)

    quote do
      {
        [unquote(expanded_component)],
        fn prev_result ->
          component_map =
            Map.fetch!(prev_result.target_world, unquote(expanded_component))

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

  defmacro anyway(component) do
    expanded_component = validate_component!(component, __CALLER__)

    quote do
      {
        [unquote(expanded_component)],
        fn prev_result ->
          %IntermediateResult{
            domain: prev_result.domain,
            target_world: prev_result.target_world
          }
        end
      }
    end
  end

  defmacro compose(queries) do
    expanded_list = Enum.map(queries, fn query -> Macro.expand(query, __CALLER__) end)
    components = Enum.flat_map(expanded_list, fn query -> elem(query, 0) end) |> Enum.uniq()
    functions = Enum.map(expanded_list, fn query -> elem(query, 1) end)

    quote do
      {
        unquote(components),
        fn prev_result ->
          Enum.reduce(unquote(functions), prev_result, fn function, acc -> function.(acc) end)
        end
      }
    end
  end

  defmacro base_compose(left, right) do
    {l_components, l_function} = Macro.expand(left, __CALLER__)
    {r_components, r_function} = Macro.expand(right, __CALLER__)
    components = (l_components ++ r_components) |> Enum.uniq()

    quote do
      {
        unquote(components),
        fn prev_result -> prev_result |> unquote(l_function).() |> unquote(r_function).() end
      }
    end
  end
end
