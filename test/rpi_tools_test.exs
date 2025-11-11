defmodule RpiToolsTest do
  use ExUnit.Case
  doctest RpiTools

  test "greets the world" do
    assert RpiTools.hello() == :world
  end
end
