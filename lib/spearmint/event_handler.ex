defmodule Spearmint.EventHandler do
  @enforce_keys [:event, :query_vector, :function, :emits]
  defstruct @enforce_keys

  defmacro __using__(_opts) do
    quote do
      import unquote(__MODULE__), only: [handler: 1]
    end
  end

  defmacro handler(opts) do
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
      {
        unquote(event),
        unquote(components),
        unquote(query_vector),
        unquote(handler_function),
        unquote(emits)
      }
    end
  end
end
