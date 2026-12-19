# Copyright (C) 2026 Aaron Schmidlkofer

defmodule Spearmint.Example.Queries.ActiveMover do
  alias Spearmint.Example.Component

  use Spearmint.SuperQuery,
    include: [Component.Position, Component.Velocity],
    exclude: [Component.Frozen]
end
