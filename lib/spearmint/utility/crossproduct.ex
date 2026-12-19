# Copyright (C) 2026 Aaron Schmidlkofer

defmodule Spearmint.Utility.CrossProduct do
  # Base case: empty list of lists
  def stream([]), do: Stream.concat([])

  # Base case: single list remaining (wraps each item in a list)
  def stream([last_list]) do
    Stream.map(last_list, &[&1])
  end

  # Recursive case: prepend each element of head to every combination from tail
  def stream([head | tail]) do
    Stream.flat_map(head, fn item ->
      tail
      |> stream()
      |> Stream.map(&[item | &1])
    end)
  end
end
