defmodule Spearmint.Example.Queries.ActiveMover do
  alias Spearmint.Example.Component

  use Spearmint.SuperQuery,
    include: [Component.Position, Component.Velocity],
    exclude: [Component.Frozen]
end
