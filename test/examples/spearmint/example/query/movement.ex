defmodule Spearmint.Example.Query.Movement do
  use Spearmint.Query
  alias Spearmint.Example.Component

  defmacro moving do
    quote do
      [
        query do
          include(Component.Position)
          include(Component.Velocity)
          exclude(Component.Frozen)
        end
      ]
    end
  end
end
