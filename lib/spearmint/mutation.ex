# Copyright (C) 2026 Aaron Schmidlkofer

defmodule Spearmint.Mutation do
  @moduledoc """
  Builds functions that update one entity's components in a world.
  """
  @enforce_keys [:components, :target_function, :mutation_function]
  defstruct @enforce_keys

  def apply(world, %__MODULE__{
        components: components,
        target_function: target_function,
        mutation_function: mutation_function
      }) do
    world_components = MapSet.new(world.__struct__.components())

    Enum.each(components, fn component ->
      if not MapSet.member?(world_components, component) do
        raise Spearmint.Exception.InvalidMutationError,
          message:
            "Mutation attempted to mutate #{Kernel.inspect(component)}. Target world has component set: #{Kernel.inspect(world.__struct__.components())}."
      end
    end)

    target = target_function.(world)
    mutation_function.(target, world)
  end

  defmacro build(target, mutations) do
    quote do
      mutation_components =
        Enum.reduce(unquote(mutations), [], fn mutation, acc -> [elem(mutation, 0) | acc] end)
        |> Enum.uniq()

      mutation_functions =
        Enum.reduce(unquote(mutations), [], fn mutation, acc -> [elem(mutation, 1) | acc] end)
        |> Enum.reverse()

      %Spearmint.Mutation{
        components: mutation_components,
        target_function: unquote(target),
        mutation_function: fn target_entity, target_world ->
          Enum.reduce(mutation_functions, target_world, fn mutation, acc ->
            mutation.(target_entity, acc)
          end)
        end
      }
    end
  end

  defmacro fresh do
    quote do
      fn target_world ->
        Spearmint.World.Fresh.get(target_world)
      end
    end
  end

  defmacro target(entity) do
    quote do
      fn target_world ->
        unquote(entity)
      end
    end
  end

  defmacro detach(component_module) do
    {
      component_module,
      quote do
        fn entity, target_world ->
          component_map = Map.fetch!(target_world, unquote(component_module))

          Map.put(target_world, unquote(component_module), Map.delete(component_map, entity))
        end
      end
    }
  end

  defmacro attach(
             component =
               {:%, _struct_metadata, [component_module, {:%{}, _map_metadata, _fields}]}
           ) do
    {
      component_module,
      quote do
        fn entity, target_world ->
          component_map = Map.fetch!(target_world, unquote(component_module))

          Map.put(
            target_world,
            unquote(component_module),
            Map.put(component_map, entity, unquote(component))
          )
        end
      end
    }
  end
end
