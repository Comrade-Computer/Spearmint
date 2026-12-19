# Copyright (C) 2026 Aaron Schmidlkofer

defmodule Spearmint.Example.Queries.Mover do
  alias Spearmint.Example.Component
  use Spearmint.SuperQuery, include: [Component.Position, Component.Velocity]
end
