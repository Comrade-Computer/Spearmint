# Run with mix test test/examples/collision_demo_test.exs
defmodule Spearmint.Example.CollisionDemoTest do
  use ExUnit.Case

  alias Spearmint.Example.CollisionDemo
  alias Spearmint.Example.Component.{Position, Velocity}

  test "the stationary entity moves right and the new entity moves left after collision" do
    final = List.last(CollisionDemo.frames())

    assert [new_id] = Map.keys(Map.fetch!(final, Position)) -- ["B"]
    refute new_id == "A"

    assert Map.fetch!(final, Position) == %{"B" => %Position{x: 12}, new_id => %Position{x: 4}}
    assert Map.fetch!(final, Velocity) == %{"B" => %Velocity{dx: 1}, new_id => %Velocity{dx: -1}}
  end
end
