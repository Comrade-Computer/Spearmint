defmodule Spearmint.Example.CollisionDemo do
  @moduledoc false

  alias Spearmint.Event.Tick
  alias Spearmint.Example.Component.{Frozen, Position, Velocity}
  alias Spearmint.Example.{Simulation, World}

  def frames do
    initial = %World{
      Position => %{"A" => %Position{x: 0}, "B" => %Position{x: 8}},
      Velocity => %{"A" => %Velocity{dx: 2}},
      Frozen => %{}
    }

    [
      initial
      | Enum.scan(1..8, initial, fn _, world -> Simulation.handle_trigger(%Tick{}, world) end)
    ]
  end

  def show do
    [initial | rest] = frames()
    IO.puts("\nA = mover   B = initially stationary   C = new entity")
    IO.puts("Tick   Position (one cell per unit)              Velocity")
    draw(0, initial)

    rest
    |> Enum.with_index(1)
    |> Enum.reduce(initial, fn {next, tick}, world ->
      positions = Map.fetch!(next, Position)

      event =
        cond do
          positions["A"] == positions["B"] ->
            "contact"

          Map.has_key?(Map.fetch!(world, Position), "A") and not Map.has_key?(positions, "A") ->
            "after collision"

          true ->
            ""
        end

      draw(tick, next, event)
      next
    end)
  end

  defp draw(tick, world, event \\ "") do
    positions = Map.fetch!(world, Position)
    velocities = Map.fetch!(world, Velocity)
    cells = Enum.group_by(positions, fn {_, pos} -> round(pos.x) end, fn {id, _} -> label(id) end)

    track =
      for x <- 0..12, into: "" do
        cells |> Map.get(x, ["·"]) |> Enum.sort() |> Enum.join() |> String.pad_trailing(3)
      end

    speeds =
      positions
      |> Map.keys()
      |> Enum.sort_by(&label/1)
      |> Enum.map_join("  ", fn id ->
        "#{label(id)}=#{if velocities[id], do: velocities[id].dx, else: "still"}"
      end)

    IO.puts("  #{tick}    |#{track}|  #{String.pad_trailing(speeds, 15)}#{event}")
  end

  defp label(id) when id in ["A", "B"], do: id
  defp label(_id), do: "C"
end
