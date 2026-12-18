defmodule Spearmint.Query do
  defmodule Result do
    @type t() :: %__MODULE__{
            domain: MapSet.t(Spearmint.Entity.t()),
            used_components: MapSet.t(module())
          }
    @enforce_keys [:domain, :used_components]
    defstruct @enforce_keys
  end

  defmodule IntermediateResult do
    @type t() :: %__MODULE__{
            domain: MapSet.t(Spearmint.Entity.t()),
            used_components: [module()],
            target_world: struct()
          }
    @enforce_keys [:domain, :used_components, :target_world]
    defstruct @enforce_keys
  end

  defmacro apply(target_world, [_first | _rest] = query_list) do
    quote do
      target_world = unquote(target_world)

      result =
        Enum.reduce(
          unquote(query_list),
          %Spearmint.Query.IntermediateResult{
            domain: Spearmint.World.LiveEntities.get(target_world),
            used_components: [],
            target_world: target_world
          },
          fn elem, acc -> elem.(acc) end
        )

      %Spearmint.Query.Result{
        domain: result.domain,
        used_components: MapSet.new(result.used_components)
      }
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

  defmacro include(component) do
    expanded_component = validate_component!(component, __CALLER__)

    quote do
      fn prev_result ->
        component_map =
          Map.fetch!(prev_result.target_world.components, unquote(expanded_component))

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
    end
  end

  defmacro exclude(component) do
    expanded_component = validate_component!(component, __CALLER__)

    quote do
      fn prev_result ->
        component_map =
          Map.fetch!(prev_result.target_world.components, unquote(expanded_component))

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
    end
  end

  defmacro anyway(component) do
    expanded_component = validate_component!(component, __CALLER__)

    quote do
      fn prev_result ->
        %IntermediateResult{
          domain: prev_result.domain,
          used_components: [unquote(expanded_component) | prev_result.used_components],
          target_world: prev_result.target_world
        }
      end
    end
  end
end
