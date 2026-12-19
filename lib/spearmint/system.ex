defmodule Spearmint.System do
  # defmacro __using__(opts) do
  #   query_vector = opts |> Keyword.get(:query_vector, [])
  #   function = opts |> Keyword.get(:function, fn x -> [] end)

  #   quote do
  #     def execute(target_world) do
  #       {domain_vector, used_components} = Spearmint.Query.apply_vector(unquote(query_vector), target_world)
  #     end
  #   end
  # end
end
