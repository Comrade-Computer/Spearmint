defmodule Spearmint.Simulation do
  defmacro __using__(opts) do
    systems =
      opts
      |> Keyword.get(:schedule, [])
      |> Enum.map(&Macro.expand(&1, __CALLER__))
      |> Enum.map(&Code.ensure_compiled!/1)

    components =
      systems
      |> Enum.flat_map(fn module -> module.components() end)
      |> Enum.uniq()

    triggers =
      systems
      |> Enum.flat_map(fn module -> module.triggers() end)
      |> Enum.uniq()

    IO.puts("Simulation: #{Kernel.inspect(triggers)} #{Kernel.inspect(components)}")

    quote do
      defmodule World do
        use Spearmint.World, components: unquote(components)
      end
    end
  end
end
