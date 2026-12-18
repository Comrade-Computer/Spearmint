defmodule Spearmint.Example.World do
  alias Spearmint.Example.Component
  use Spearmint.World, components: [Component.Position, Component.Velocity, Component.Frozen]
end
