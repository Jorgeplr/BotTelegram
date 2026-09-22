require "test_helper"

# Telegram rejects a whole message with HTTP 400 when MarkdownV2 markup is
# unbalanced. Reminder text is written by users, so these guard the escaping at
# the boundary rather than inside Md alone.
class TelegramEscapingTest < ActiveSupport::TestCase
  RESERVED = "_*[]()~`>#+-=|{}.!".freeze

  class FakeWeather
    Place = WeatherService::Place

    def geocode(name)
      Place.new(name: name, country: "Ecuador", latitude: -2.19, longitude: -79.88,
                timezone: "America/Guayaquil")
    end

    def current(**)
      {
        "current" => { "temperature_2m" => 27, "apparent_temperature" => 29,
                       "relative_humidity_2m" => 80, "weather_code" => 0, "wind_speed_10m" => 8 },
        "daily" => { "temperature_2m_max" => [30], "temperature_2m_min" => [22],
                     "precipitation_probability_max" => [10], "weather_code" => [0] }
      }
    end
  end

  def process(text)
    TelegramUpdateProcessor.call({
      "message" => {
        "chat" => { "id" => 4242 },
        "from" => { "id" => 4242, "first_name" => "Jorge" },
        "text" => text
      }
    }, weather: FakeWeather.new)
  end

  # Every reserved character must carry a backslash, and no backslash may be
  # left dangling in front of a harmless character.
  def assert_valid_markdown_v2(text)
    scanner = text.to_s.dup
    until scanner.empty?
      char = scanner.slice!(0)

      if char == "\\"
        assert_not_empty scanner, "barra invertida al final de: #{text.inspect}"
        scanner.slice!(0)
      elsif char == "*" || char == "`"
        # Our own markup: find its closing partner.
        closing = scanner.index(char)
        assert_not_nil closing, "marca #{char} sin cerrar en: #{text.inspect}"
        scanner.slice!(0..closing)
      else
        assert_not_includes RESERVED.delete("*`"), char,
                            "carácter reservado #{char.inspect} sin escapar en: #{text.inspect}"
      end
    end
  end

  test "the help text is valid MarkdownV2" do
    assert_valid_markdown_v2(BotMessages::HELP)
  end

  test "every static message is valid MarkdownV2" do
    [
      BotMessages::ASK_CITY, BotMessages::UNKNOWN_COMMAND, BotMessages::NO_CITY,
      BotMessages::NOTHING_TO_CANCEL, BotMessages::CANCELLED,
      BotMessages::WEATHER_UNAVAILABLE, BotMessages::RECORDAR_USAGE,
      BotMessages::CLIMADIARIO_USAGE
    ].each { |message| assert_valid_markdown_v2(message) }
  end

  test "a reminder full of reserved characters survives" do
    process("/start")
    process("Guayaquil")

    reply = process("/recordar 07:00 diario Leer *El Quijote*_de_noche (cap. 3-4)")

    assert_equal "Leer *El Quijote*_de_noche (cap. 3-4)", Reminder.last.message
    assert_valid_markdown_v2(reply.text)
    assert_valid_markdown_v2(process("/recordatorios").text)
  end

  test "an underscore in a reminder does not open an entity" do
    process("/start")
    process("Guayaquil")
    process("/recordar 08:00 diario revisar user_name_field")

    listing = process("/recordatorios").text

    assert_includes listing, "user\\_name\\_field"
    assert_valid_markdown_v2(listing)
  end

  test "a city name with punctuation survives" do
    process("/start")
    reply = process("Saint-Denis (Île-de-France)")

    assert_valid_markdown_v2(reply.text)
    assert_includes reply.text, "Saint\\-Denis"
  end

  test "the weather report is valid MarkdownV2" do
    process("/start")
    process("Guayaquil")

    assert_valid_markdown_v2(process("/clima").text)
  end

  test "validation errors are escaped" do
    process("/start")
    process("Guayaquil")

    reply = process("/recordar 07:00 diario #{'x' * 5}")

    assert_valid_markdown_v2(reply.text)
  end
end
