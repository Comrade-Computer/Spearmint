defmodule Spearmint.System do
  defmacro __using__(_opts) do
    quote do
      use Spearmint.Mutation
      use Spearmint.Query
      use Spearmint.EventHandler

      import unquote(__MODULE__), only: [system: 1]
    end
  end

  defmacro system(opts) do
    event_handlers =
      opts
      |> Keyword.get(:event_handlers, [])
      |> Macro.expand(__CALLER__)
      |> Enum.map(fn handler -> Macro.expand(handler, __CALLER__) end)
      |> Enum.map(fn {:{}, _meta, [event, components, query_vector, handler_function, emits]} ->
        %{
          event: event,
          components: components,
          query_vector: query_vector,
          handler_function: handler_function,
          emits: emits
        }
      end)

    triggers =
      event_handlers
      |> Enum.map(&Map.get(&1, :event))

    components =
      event_handlers
      |> Enum.flat_map(&Map.get(&1, :components))
      |> Enum.uniq()

    event_handlers_by_trigger =
      event_handlers
      |> Enum.map(fn handler ->
        {handler.event, handler}
      end)
      |> Map.new()

    emissions_map =
      Map.new(event_handlers, fn handler ->
        {handler.event, handler.emits}
      end)

    # Verify no duplicate triggers
    duplicate_triggers =
      triggers
      |> Enum.frequencies()
      |> Enum.filter(fn {_item, count} -> count > 1 end)
      |> Enum.map(fn {item, _count} -> item end)

    if not Enum.empty?(duplicate_triggers) do
      raise Spearmint.Exception.DuplicateHandlerError,
        message:
          "Duplicate event handlers for #{Kernel.inspect(duplicate_triggers)} declared in #{Kernel.inspect(__CALLER__.module)}"
    end

    trigger_handlers_ast =
      triggers
      |> Enum.map(fn trigger ->
        handler = Map.fetch!(event_handlers_by_trigger, trigger)

        quote do
          def handle_event(%unquote(trigger){} = trigger_event, target_world) do
            Enum.map(unquote(handler.query_vector), fn {_components, func} ->
              Spearmint.Query.execute(func, target_world)
            end)
            |> Spearmint.Utility.CrossProduct.stream()
            |> Enum.map(fn query_result ->
              execute_single_result(
                query_result,
                target_world,
                unquote(handler.handler_function),
                unquote(handler.components),
                unquote(handler.emits)
              )
            end)
            |> Enum.reduce({[], []}, fn {result_mutations, result_emissions},
                                        {acc_mutations, acc_emissions} ->
              {[result_mutations | acc_mutations], [result_emissions, acc_emissions]}
            end)
            |> (fn {mutations, emissions} ->
                  {mutations |> Enum.reverse() |> Enum.concat(),
                   emissions |> Enum.reverse() |> List.flatten()}
                end).()
          end
        end
      end)

    quote do
      defmodule World do
        use Spearmint.World, components: unquote(components)
      end

      defp execute_single_result(result_tuple, target_world, func, components, emits) do
        micro_world = __MODULE__.World.project(target_world, result_tuple)
        {mutations, emissions} = func.(result_tuple, micro_world)

        # Validate Mutations are valid on micro_world
        mutations
        |> Enum.each(fn %Spearmint.Mutation{components: mutation_components} ->
          if not Enum.all?(mutation_components, &Enum.member?(components, &1)) do
            raise Spearmint.Exception.UndeclaredMutationError,
                  "Undeclared Mutation on #{Kernel.inspect(mutation_components)} by #{Kernel.inspect(__MODULE__)}."
          end
        end)

        # Emissions are declared by emits
        emissions
        |> Enum.each(fn emission ->
          if not Enum.member?(emits, emission.__struct__) do
            raise Spearmint.Exception.UndeclaredEmissionError,
              message:
                "Undeclared emission #{Kernel.inspect(emission.__struct__)} by #{Kernel.inspect(__MODULE__)}."
          end
        end)

        {mutations, emissions}
      end

      unquote_splicing(trigger_handlers_ast)

      @components unquote(components)
      @emissions_map unquote(Macro.escape(emissions_map))
      @triggers unquote(triggers)

      def components, do: @components
      def emissions_map, do: @emissions_map
      def triggers, do: @triggers
    end
  end
end
