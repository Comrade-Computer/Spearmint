defmodule Spearmint.Utility.CrossProductTest do
  use ExUnit.Case, async: true

  alias Spearmint.Utility.CrossProduct

  test "no queries or an empty domain yield no combinations" do
    assert Enum.to_list(CrossProduct.stream([])) == []
    assert Enum.to_list(CrossProduct.stream([["a"], MapSet.new(), ["b"]])) == []
  end

  test "a single domain yields one-element lists" do
    assert Enum.to_list(CrossProduct.stream([["a", "b"]])) == [["a"], ["b"]]
  end

  test "combinations preserve query positions and allow repeated entities" do
    domains = [MapSet.new(["a", "b"]), MapSet.new(["a", "d"]), MapSet.new(["c"])]

    assert Enum.sort(CrossProduct.stream(domains)) == [
             ["a", "a", "c"],
             ["a", "d", "c"],
             ["b", "a", "c"],
             ["b", "d", "c"]
           ]
  end
end
