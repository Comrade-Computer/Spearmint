defmodule Spearmint.Example.Query.Movement do
  alias Spearmint.Query
  alias Spearmint.Example.Component

  defmacro moving do
    quote do
      [
        Query.compose([
          Query.include(Component.Position),
          Query.include(Component.Velocity),
          Query.exclude(Component.Frozen)
        ])
      ]
    end
  end
end
