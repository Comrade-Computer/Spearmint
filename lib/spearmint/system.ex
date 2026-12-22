# Copyright (C) 2026 Aaron Schmidlkofer

defmodule Spearmint.System do
  defmacro __using__(opts) do
    event_handlers =
      opts
      |> Keyword.get(:event_handlers, [])
      |> Enum.map(fn handler -> Macro.expand(handler, __CALLER__) end)
      |> Enum.map(&Code.ensure_compiled!/1)

    triggers =
      event_handlers
      |> Enum.map(fn handler -> handler.event() end)

    event_handlers_by_trigger =
      event_handlers
      |> Enum.map(fn handler -> {handler.event(), handler} end)
      |> Map.new()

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

    components =
      event_handlers
      |> Enum.flat_map(fn handler -> handler.components() end)

    emissions_map =
      Map.new(event_handlers, fn handler ->
        {handler.event(), handler}
      end)

    trigger_handlers_ast =
      triggers
      |> Enum.map(fn trigger ->
        handler = Map.fetch!(event_handlers_by_trigger, trigger)

        quote do
          def handle_event(%unquote(trigger){} = trigger_event, target_world) do
            unquote(handler).handle_event(trigger_event, target_world)
          end
        end
      end)

    quote do
      defmodule World do
        use Spearmint.World, components: unquote(components)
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
