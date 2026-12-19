defmodule Spearmint.Query do
  @moduledoc """
  Selects entities from a world in the style of Core ECS.

  The query returns a `Spearmint.Query.Result`.
  """
  @enforce_keys [:components, :function]
  defstruct @enforce_keys

  defmodule IntermediateResult do
    @moduledoc """
    Carries query state from one filter to the next.
    """

    @type t() :: %__MODULE__{
            domain: MapSet.t(Spearmint.Entity.t()),
            used_components: [module()],
            target_world: struct()
          }
    @enforce_keys [:domain, :used_components, :target_world]
    defstruct @enforce_keys
  end

  @type query_function :: (IntermediateResult.t() -> IntermediateResult.t())
  @type t :: %__MODULE__{
    components: MapSet.t(module()),
    function: query_function()
  }

  defp validate_component!(component, caller_env) do
    expanded_component = Macro.expand(component, caller_env)

    if not is_atom(expanded_component) do
      raise ArgumentError,
            "expected a component struct module, got: #{Macro.to_string(component)}"
    end

    Macro.struct_info!(expanded_component, caller_env)
    expanded_component
  end

  @spec include(module()) :: t()
  defmacro include(component) do
    expanded_component = validate_component!(component, __CALLER__)

    quote do
      %Spearmint.Query{
        components: MapSet.new([unquote(component)]),
        function: fn prev_result ->
          component_map =
            Map.fetch!(prev_result.target_world, unquote(expanded_component))

          %IntermediateResult{
            domain:
              prev_result.domain
              |> MapSet.filter(fn entity ->
                Map.has_key?(component_map, entity)
              end),
            used_components: [unquote(expanded_component) | prev_result.used_components],
            target_world: prev_result.target_world
          }
        end
      }
    end
  end

  @spec exclude(module()) :: t()
  defmacro exclude(component) do
    expanded_component = validate_component!(component, __CALLER__)

    quote do
      %Spearmint.Query{
        components: MapSet.new([unquote(component)]),
        function: fn prev_result ->
          component_map =
            Map.fetch!(prev_result.target_world, unquote(expanded_component))

          %IntermediateResult{
            domain:
              prev_result.domain
              |> MapSet.filter(fn entity ->
                not Map.has_key?(component_map, entity)
              end),
            used_components: prev_result.used_components,
            target_world: prev_result.target_world
          }
        end
      }
    end
  end

  @spec anyway(module()) :: t()
  defmacro anyway(component) do
    expanded_component = validate_component!(component, __CALLER__)

    quote do
      %Spearmint.Query{
        components: MapSet.new([unquote(component)]),
        function: fn prev_result ->
          %IntermediateResult{
            domain: prev_result.domain,
            used_components: [unquote(expanded_component) | prev_result.used_components],
            target_world: prev_result.target_world
          }
        end
      }
    end
  end

  @spec compose(t(), t()) :: t()
  defmacro compose(left, right) do
    quote do
      %Spearmint.Query{
        components: MapSet.union(unquote(left).components, unquote(right).components),
        function: fn x ->
          x |> unquote(left).function.() |> unquote(right).function.()
        end
      }
    end
  end
end
