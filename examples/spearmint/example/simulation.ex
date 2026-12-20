defmodule Spearmint.Example.Simulation do
  use Spearmint.Simulation,
    schedule: [Spearmint.Example.System.Collision, Spearmint.Example.System.Inertia]
end
