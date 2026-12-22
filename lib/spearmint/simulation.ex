defmodule Spearmint.Simulation do
  defmacro __using__(opts) do
    schedule =
      opts
      |> Keyword.get(:schedule, [])
      |> Enum.map(fn system -> Macro.expand(system, __CALLER__) |> Code.ensure_compiled!() end)

    # Currently, the schedule is simply a list of systems
    # However, when async execution is introduced the schedule will be more mulitfaceted
    systems = schedule

    components =
      systems
      |> Enum.flat_map(fn module -> module.components() end)
      |> Enum.uniq()

    triggers =
      systems
      |> Enum.flat_map(fn module -> module.triggers() end)
      |> Enum.uniq()

    trigger_handlers_ast =
      triggers
      |> Enum.map(fn trigger ->
        # The subschedule is a subset of the main schedule that only contains systems that react to the trigger event
        subschedule = schedule |> Enum.filter(fn system -> trigger in system.triggers() end)

        quote do
          def handle_event(%unquote(trigger){} = trigger_event, target_world) do
            unquote(subschedule)
            |> Enum.reduce(target_world, fn system, world ->
              {mutations, _emissions} = system.handle_event(trigger_event, world)

              mutations
              |> Enum.reduce(world, fn mutation, acc ->
                Spearmint.Mutation.apply(acc, mutation)
              end)
            end)
          end
        end
      end)

    quote do
      defmodule World do
        use Spearmint.World, components: unquote(components)
      end

      unquote_splicing(trigger_handlers_ast)
    end
  end
end
