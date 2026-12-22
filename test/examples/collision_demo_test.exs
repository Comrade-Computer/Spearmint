# Run with mix test test/examples/collision_demo_test.exs
defmodule Spearmint.Example.CollisionDemoTest do
  use ExUnit.Case, async: true

  alias Spearmint.Example.CollisionDemo
  alias Spearmint.Example.Component.Position
  alias Spearmint.Example.Component.Velocity

  test "the stationary entity moves right and the new entity moves left after collision" do
    final = List.last(CollisionDemo.frames())

    positions = Map.fetch!(final, Position)
    assert [new_id] = Map.keys(positions) -- ["B"]
    refute new_id == "A"

    assert positions == %{"B" => %Position{x: 12}, new_id => %Position{x: 4}}
    assert Map.fetch!(final, Velocity) == %{"B" => %Velocity{dx: 1}, new_id => %Velocity{dx: -1}}
  end
end
