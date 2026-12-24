# Copyright (C) 2026 Aaron Schmidlkofer

defmodule Spearmint.Mutation do
  @moduledoc """
  Builds functions that update one entity's components in a world.
  """
  @enforce_keys [:components, :target_function, :mutation_function]
  defstruct @enforce_keys

  defmacro __using__(_opts) do
    quote do
      import unquote(__MODULE__), only: [mutation: 1]
    end
  end

  defp validate_module!(component, caller_env) do
    expanded_component = Macro.expand(component, caller_env)

    if not is_atom(expanded_component) do
      raise ArgumentError,
            "expected a component struct module, got: #{Macro.to_string(component)}"
    end

    Macro.struct_info!(expanded_component, caller_env)
    expanded_component
  end

  defp validate_component_struct!(argument, caller_env) do
    component_struct = Macro.expand(argument, caller_env)

    case component_struct do
      {:%, _struct_metadata, [component_module, {:%{}, _map_metadata, _fields}]} ->
        {component_module, component_struct}

      _ ->
        raise ArgumentError, message: "Expected a structure, found #{Macro.to_string(argument)}"
    end
  end

  defp compile_target({:fresh, _metadata, _args = []}) do
    quote do
      &Spearmint.World.Fresh.get/1
    end
  end

  defp compile_target({:target, _metadata, [target]}) do
    quote do
      fn _target_world -> unquote(target) end
    end
  end

  defp compile_target({:fresh, _metadata, block}) when is_list(block) do
    raise ArgumentError,
      message: "Incorrect arity to fresh. Expected arity=0 found arity=#{length(block)}"
  end

  defp compile_target({:target, _metadata, block}) when is_list(block) do
    raise ArgumentError,
      message: "Incorrect arity to target. Expected arity=1 found arity=#{length(block)}"
  end

  defp compile_target(bad_target) do
    raise ArgumentError,
      message:
        "Unexpected #{Macro.to_string(bad_target)}. Must be a target directive: target or fresh"
  end

  defp compile_mutation({:attach, _metadata, [argument]}, caller_env) do
    {component_module, component_struct} = validate_component_struct!(argument, caller_env)
    validate_module!(component_module, caller_env)

    quote do
      {unquote(component_module),
       fn entity, target_world ->
         component_map = Map.fetch!(target_world, unquote(component_module))

         Map.put(
           target_world,
           unquote(component_module),
           Map.put(component_map, entity, unquote(component_struct))
         )
       end}
    end
  end

  defp compile_mutation({:detach, _metadata, [argument]}, caller_env) do
    component_module = validate_module!(argument, caller_env)

    quote do
      {unquote(component_module),
       fn entity, target_world ->
         component_map = Map.fetch!(target_world, unquote(component_module))

         Map.put(target_world, unquote(component_module), Map.delete(component_map, entity))
       end}
    end
  end

  defp compile_mutation({directive, _metadata, block}, _caller_env)
       when is_list(block) and directive in [:attach, :detach] do
    raise ArgumentError,
      message:
        "Incorrect arity to #{Kernel.inspect(directive)}. Expected arity=1 found arity=#{length(block)}"
  end

  defp compile_mutation({directive, _metadata, block}, _caller_env)
       when directive in [:attach, :detach] do
    raise ArgumentError,
      message:
        "Unexpected argument to #{Kernel.inspect(directive)}. Should be a structure, found #{Macro.to_string(block)}"
  end

  defp compile_mutation(unexpected_literal, _caller_env) do
    raise ArgumentError,
      message:
        "Unexpected literal #{Macro.to_string(unexpected_literal)}. Must be a mutation directive: attach or detach"
  end

  defp compile_mutations([], _caller_env) do
    raise ArgumentError,
      message:
        "#{Kernel.inspect(__MODULE__)} mutation block found with no mutations. At least one mutation must be declared."
  end

  defp compile_mutations(mutations, caller_env) when is_list(mutations) do
    mutations |> Enum.map(&compile_mutation(&1, caller_env))
  end

  defmacro mutation(do: {:__block__, _metadata, clauses}) when is_list(clauses) do
    if Enum.empty?(clauses) do
      raise ArgumentError,
        message:
          "A mutation must have a targeting clause and then one or more mutation clauses."
    end

    target_function = compile_target(Enum.at(clauses, 0) |> Macro.expand(__CALLER__))
    mutations = Enum.drop(clauses, 1)

    if Enum.empty?(mutations) do
      raise ArgumentError,
            "A mutation requires at least one attach or detach directive after its target."
    end

    {components_list_list, functions_list_reversed} =
      mutations
      |> (fn mutations -> compile_mutations(mutations, __CALLER__) end).()
      |> Enum.reduce({[], []}, fn {element_components, element_function},
                                  {acc_components, acc_functions} ->
        {[element_components | acc_components], [element_function | acc_functions]}
      end)

    components = components_list_list |> List.flatten() |> Enum.uniq()
    functions_list = Enum.reverse(functions_list_reversed)

    quote do
      %Spearmint.Mutation{
        components: unquote(components),
        target_function: unquote(target_function),
        mutation_function: fn target_entity, target_world ->
          Enum.reduce(unquote(functions_list), target_world, fn mutation, acc ->
            mutation.(target_entity, acc)
          end)
        end
      }
    end
  end

  defmacro mutation(do: _single_statement) do
    raise ArgumentError:
            "A mutation requires at least one attach or detach directive after its target. This mutation has only one statement so it is either missing a targeting or a mutation directive."
  end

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
end
