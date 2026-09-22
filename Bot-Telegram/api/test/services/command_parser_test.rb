require "test_helper"

class CommandParserTest < ActiveSupport::TestCase
  test "extracts name and arguments" do
    command = CommandParser.call("/clima Guayaquil")

    assert_equal "clima", command.name
    assert_equal "Guayaquil", command.args
  end

  test "strips the bot mention used in groups" do
    assert_equal "ayuda", CommandParser.call("/ayuda@MiRutinaBot").name
  end

  test "resolves aliases and accents" do
    assert_equal "clima", CommandParser.call("/weather").name
    assert_equal "pronostico", CommandParser.call("/pronóstico").name
    assert_equal "borrar", CommandParser.call("/eliminar 3").name
  end

  test "returns nil for plain text" do
    assert_nil CommandParser.call("hola")
    assert_nil CommandParser.call("")
    assert_nil CommandParser.call(nil)
  end
end
