defmodule Spearmint.Utility.CrossProductTest do
  use ExUnit.Case, async: true

  alias Spearmint.Utility.CrossProduct

  test "no queries or an empty domain yield no combinations" do
    assert CrossProduct.stream([]) |> Enum.to_list() == []
    assert CrossProduct.stream([["a"], MapSet.new(), ["b"]]) |> Enum.to_list() == []
  end

  test "a single domain yields one-element lists" do
    assert CrossProduct.stream([["a", "b"]]) |> Enum.to_list() == [["a"], ["b"]]
  end

  test "combinations preserve query positions and allow repeated entities" do
    domains = [MapSet.new(["a", "b"]), MapSet.new(["a", "d"]), MapSet.new(["c"])]

    assert CrossProduct.stream(domains) |> Enum.sort() == [
             ["a", "a", "c"],
             ["a", "d", "c"],
             ["b", "a", "c"],
             ["b", "d", "c"]
           ]
  end
end
