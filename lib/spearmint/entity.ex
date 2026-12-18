# Copyright (C) 2026 Aaron Schmidlkofer

defmodule Spearmint.Entity do
  @moduledoc """
  Entities are only identifiers.
  An entity exists only if it at least one component is associated with it.
  """
  @type t :: binary()
end
