defmodule Spearmint.Example.Queries.Mover do
  alias Spearmint.Example.Component
  use Spearmint.SuperQuery, include: [Component.Position, Component.Velocity]
end
