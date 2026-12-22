# Copyright (C) 2026 Aaron Schmidlkofer

defmodule Spearmint.Example.System.Inertia do
  use Spearmint.System,
    event_handlers: [__MODULE__.TickHandler]
end
