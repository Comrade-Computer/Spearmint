# Copyright (C) 2026 Aaron Schmidlkofer

defmodule Spearmint.SuperQuery.Phi do
  @moduledoc """
  Represents an empty `Spearmint.SuperQuery` with no components specified in
  `:include`, `:exclude`, or `:anyway`.

  Use it in tests or as a minimal base case for queries.
  """

  use Spearmint.SuperQuery
end
