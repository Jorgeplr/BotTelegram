require "test_helper"

class DayTokenParserTest < ActiveSupport::TestCase
  test "parses single letters" do
    assert_equal [1], DayTokenParser.call("L")
    assert_equal [0], DayTokenParser.call("d")
  end

  test "parses ranges" do
    assert_equal [1, 2, 3, 4, 5], DayTokenParser.call("L-V")
  end

  test "wraps ranges around the week" do
    assert_equal [0, 1, 5, 6], DayTokenParser.call("V-L")
  end

  test "parses comma separated values" do
    assert_equal [1, 3, 5], DayTokenParser.call("L,X,V")
  end

  test "parses letter runs" do
    assert_equal [1, 3, 5], DayTokenParser.call("lxv")
  end

  test "parses keywords" do
    assert_equal (0..6).to_a, DayTokenParser.call("diario")
    assert_equal [0, 6], DayTokenParser.call("finde")
    assert_equal [1, 2, 3, 4, 5], DayTokenParser.call("semana")
  end

  test "parses accented day names" do
    assert_equal [3], DayTokenParser.call("miércoles")
  end

  test "returns nil for junk" do
    assert_nil DayTokenParser.call("Tomar")
    assert_nil DayTokenParser.call("")
    assert_nil DayTokenParser.call(nil)
  end
end
