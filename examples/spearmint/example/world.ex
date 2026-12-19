# Copyright (C) 2026 Aaron Schmidlkofer

defmodule Spearmint.Example.World do
  alias Spearmint.Example.Component

  use Spearmint.World,
    fresh: &UUID.uuid4/0,
    components: [Component.Position, Component.Velocity, Component.Frozen]
end
