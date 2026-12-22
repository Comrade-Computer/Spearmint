# Copyright (C) 2026 Aaron Schmidlkofer

defmodule Spearmint.EventHandler do
  @spec __using__(keyword()) :: any()
  defmacro __using__(opts) do
    event = opts |> Keyword.fetch!(:event) |> Macro.expand(__CALLER__)

    query_vector =
      opts
      |> Keyword.get(:query_vector, [])
      |> Macro.expand(__CALLER__)
      |> Enum.map(fn query -> Macro.expand(query, __CALLER__) end)

    handler_function =
      opts
      |> Keyword.get(
        :handler_function,
        quote do
          fn event, world -> {[], []} end
        end
      )

    emits =
      opts |> Keyword.get(:emits, []) |> Enum.map(fn emit -> Macro.expand(emit, __CALLER__) end)

    components =
      Enum.flat_map(query_vector, fn query -> elem(query, 0) end)
      |> Enum.map(fn comp -> Macro.expand(comp, __CALLER__) end)
      |> Enum.uniq()

    quote do
      @emits MapSet.new(unquote(emits))
      @components MapSet.new(unquote(components))

      defmodule World do
        use Spearmint.World, components: unquote(components)
      end

      defp execute_single_result(result_tuple, target_world, func) do
        micro_world = __MODULE__.World.project(target_world, result_tuple)
        {mutations, emissions} = func.(result_tuple, micro_world)

        # Validate Mutations are valid on micro_world
        mutations
        |> Enum.each(fn %Spearmint.Mutation{components: components} ->
          if not Enum.all?(components, &MapSet.member?(@components, &1)) do
            raise Spearmint.Exception.UndeclaredMutationError,
                  "Undeclared Mutation on #{Kernel.inspect(components)} by #{Kernel.inspect(__MODULE__)}."
          end
        end)

        # Emissions are declared by emits
        emissions
        |> Enum.each(fn emission ->
          if not MapSet.member?(@emits, emission.__struct__) do
            raise Spearmint.Exception.UndeclaredEmissionError,
              message:
                "Undeclared emission #{Kernel.inspect(emission.__struct__)} by #{Kernel.inspect(__MODULE__)}."
          end
        end)

        {mutations, emissions}
      end

      def handle_event(%unquote(event){} = trigger_event, target_world) do
        Enum.map(unquote(query_vector), fn {_components, func} ->
          Spearmint.Query.execute(func, target_world)
        end)
        |> Spearmint.Utility.CrossProduct.stream()
        |> Enum.map(fn query_result ->
          execute_single_result(query_result, target_world, unquote(handler_function))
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

      def components, do: unquote(components)
      def event, do: unquote(event)
      def emits, do: unquote(emits)
    end
  end
end
