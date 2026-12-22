defmodule Spearmint.Example.CollisionDemo do
  @moduledoc false

  alias Spearmint.Event.Tick
  alias Spearmint.Example.Component.Frozen
  alias Spearmint.Example.Component.Position
  alias Spearmint.Example.Component.Velocity
  alias Spearmint.Example.Simulation
  alias Spearmint.Example.World

  @spec frames() :: [World.t()]
  def frames do
    initial = %World{
      Position => %{"A" => %Position{x: 0}, "B" => %Position{x: 8}},
      Velocity => %{"A" => %Velocity{dx: 2}},
      Frozen => %{}
    }

    [
      initial
      | Enum.scan(1..8, initial, fn _tick, world ->
          {next, _processed_events} = Simulation.handle_event(%Tick{}, world)
          next
        end)
    ]
  end

  @spec show() :: World.t()
  def show do
    [initial | rest] = frames()
    IO.puts("\nA = mover   B = initially stationary   C = new entity")
    IO.puts("Tick   Position (one cell per unit)              Velocity")
    draw(0, initial)

    rest
    |> Enum.with_index(1)
    |> Enum.reduce(initial, fn {next, tick}, world ->
      previous_positions = Map.fetch!(world, Position)
      positions = Map.fetch!(next, Position)

      event =
        cond do
          positions["A"] == positions["B"] ->
            "contact"

          Map.has_key?(previous_positions, "A") and not Map.has_key?(positions, "A") ->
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

    cells =
      Enum.group_by(positions, fn {_id, pos} -> round(pos.x) end, fn {id, _position} ->
        label(id)
      end)

    track =
      for x <- 0..12, into: "" do
        cells |> Map.get(x, ["·"]) |> Enum.sort() |> Enum.join() |> String.pad_trailing(3)
      end

    speeds =
      positions
      |> Map.keys()
      |> Enum.sort_by(&label/1)
      |> Enum.map_join("  ", fn id ->
        "#{label(id)}=#{speed(velocities[id])}"
      end)

    IO.puts("  #{tick}    |#{track}|  #{String.pad_trailing(speeds, 15)}#{event}")
  end

  defp speed(nil), do: "still"
  defp speed(%Velocity{dx: dx}), do: dx

  defp label(id) when id in ["A", "B"], do: id
  defp label(_id), do: "C"
end
