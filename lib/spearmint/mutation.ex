# Copyright (C) 2026 Aaron Schmidlkofer

defmodule Spearmint.Mutation do
  @moduledoc """
  Builds functions that update one entity's components in a world.
  """
  @type t(component) :: (Spearmint.World.t(component) -> Spearmint.World.t(component))

  def apply(world, [target_func | mutations]) do
    target = target_func.(world)
    Enum.reduce(mutations, world, fn mutation, acc -> mutation.(target, acc) end)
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
    quote do
      fn entity, target_world ->
        component_map = Map.fetch!(target_world, unquote(component_module))

        Map.put(target_world, unquote(component_module), Map.delete(component_map, entity))
      end
    end
  end

  defmacro attach(component) do
    quote do
      fn entity, target_world ->
        component_map = Map.fetch!(target_world, unquote(component).__struct__)

        Map.put(
          target_world,
          unquote(component).__struct__,
          Map.put(component_map, entity, unquote(component))
        )
      end
    end
  end
end
