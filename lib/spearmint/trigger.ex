defmodule Spearmint.Trigger do
  defp validate_event!(event, caller_env) do
    expanded_event = Macro.expand(event, caller_env)

    if not is_atom(expanded_event) do
      raise ArgumentError,
            "expected a event struct module, got: #{Macro.to_string(event)}"
    end

    Macro.struct_info!(expanded_event, caller_env)
    expanded_event
  end

  @spec basic(module(), list(), function()) :: Macro.t()
  defmacro basic(event, query_vector, handler) do
    expanded_event = validate_event!(event, __CALLER__)

    quote do
      {unquote(expanded_event), {unquote(query_vector), unquote(handler)}}
    end
  end
end
