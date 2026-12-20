# Copyright (C) 2026 Aaron Schmidlkofer

defmodule Spearmint.Example.SuperQueries.ActiveMover do
  alias Spearmint.Example.Component

  use Spearmint.SuperQuery,
    include: [Component.Position, Component.Velocity],
    exclude: [Component.Frozen]
end
