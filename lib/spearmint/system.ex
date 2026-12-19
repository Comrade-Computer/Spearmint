# Copyright (C) 2026 Aaron Schmidlkofer

defmodule Spearmint.System do
  defmacro __using__(opts) do
    query_vector =
      opts |> Keyword.get(:query_vector, []) |> Enum.map(&Macro.expand(&1, __CALLER__))

    components = query_vector |> Enum.flat_map(fn query -> elem(query, 0) end) |> Enum.uniq()

    query_functions = query_vector |> Enum.map(fn query -> elem(query, 1) end)

    function =
      opts
      |> Keyword.get(
        :function,
        quote do
          fn _query_result, _world -> [] end
        end
      )

    quote do
      defmodule World do
        use Spearmint.World, components: unquote(components)
      end

      defp execute_single_result(result_tuple, target_world) do
        micro_world = __MODULE__.World.project(target_world, result_tuple)
        unquote(function).(result_tuple, micro_world)
      end

      def execute(target_world) do
        subdomain_vector =
          Enum.map(unquote(query_functions), fn func ->
            Spearmint.Query.execute(func, target_world)
          end)

        Spearmint.Utility.CrossProduct.stream(subdomain_vector)
        |> Enum.flat_map(fn query_result -> execute_single_result(query_result, target_world) end)
        |> Enum.reduce(target_world, fn mutation_list, acc -> Spearmint.Mutation.apply(acc, mutation_list) end)
      end
    end
  end
end
