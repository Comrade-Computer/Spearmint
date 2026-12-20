# Copyright (C) 2026 Aaron Schmidlkofer

defmodule Spearmint.System do
  @spec __using__(keyword()) :: any()
  defmacro __using__(opts) do
    triggers_map =
      opts
      |> Keyword.get(:triggers, [])
      |> Enum.map(fn {trigger, {query_vector, function}} ->
        {Macro.expand(trigger, __CALLER__),
         {Macro.expand(query_vector, __CALLER__)
          |> Enum.map(fn query -> Macro.expand(query, __CALLER__) end),
          Macro.expand(function, __CALLER__)}}
      end)
      |> Map.new()

    triggers = triggers_map |> Map.keys()

    components =
      triggers_map
      |> Enum.map(fn {_trigger, {query_vector, _function}} -> query_vector end)
      |> Enum.flat_map(fn query_vector ->
        Enum.flat_map(query_vector, fn query -> elem(query, 0) end)
      end)
      |> Enum.map(fn comp -> Macro.expand(comp, __CALLER__) end)
      |> Enum.uniq()

    trigger_handlers_ast =
      triggers
      |> Enum.map(fn trigger ->
        {query_vector, handler_function} = Map.fetch!(triggers_map, trigger)
        query_functions = query_vector |> Enum.map(fn {_components, function} -> function end)

        quote do
          def handle_trigger(%unquote(trigger){} = trigger_event, target_world) do
            Enum.map(unquote(query_functions), fn func ->
              Spearmint.Query.execute(func, target_world)
            end)
            |> Spearmint.Utility.CrossProduct.stream()
            |> Enum.flat_map(fn query_result ->
              execute_single_result(query_result, target_world, unquote(handler_function))
            end)
            |> Enum.reduce(target_world, fn mutation_list, acc ->
              Spearmint.Mutation.apply(acc, mutation_list)
            end)
          end
        end
      end)

    quote do
      defmodule World do
        use Spearmint.World, components: unquote(components)
      end

      defp execute_single_result(result_tuple, target_world, func) do
        micro_world = __MODULE__.World.project(target_world, result_tuple)
        func.(result_tuple, micro_world)
      end

      unquote_splicing(trigger_handlers_ast)

      def handle_trigger(_event, target_world) do
        target_world
      end

      def components, do: unquote(components)
      def triggers, do: unquote(triggers)
    end
  end
end
