require "test_helper"

class WeatherReportTest < ActiveSupport::TestCase
  CURRENT = {
    "current" => {
      "temperature_2m" => 27.4, "apparent_temperature" => 30.1,
      "relative_humidity_2m" => 78, "weather_code" => 61, "wind_speed_10m" => 12.3
    },
    "daily" => {
      "temperature_2m_max" => [31.0], "temperature_2m_min" => [23.2],
      "precipitation_probability_max" => [65], "weather_code" => [61]
    }
  }.freeze

  test "renders the current conditions in Spanish" do
    text = WeatherReport.current(city: "Guayaquil", payload: CURRENT)

    assert_includes text, "Guayaquil"
    assert_includes text, "Lluvia ligera"
    assert_includes text, "27°C"
    assert_includes text, "78%"
    assert_includes text, "65%"
  end

  test "renders a multi day forecast" do
    payload = {
      "daily" => {
        "time" => ["2026-09-23", "2026-09-24"],
        "temperature_2m_max" => [31.0, 30.0],
        "temperature_2m_min" => [23.0, 22.0],
        "precipitation_probability_max" => [65, 10],
        "weather_code" => [61, 0]
      }
    }

    text = WeatherReport.forecast(city: "Quito", payload: payload)

    assert_includes text, "Quito"
    assert_includes text, "Miércoles 23/9"
    assert_includes text, "Despejado"
  end

  test "tolerates missing values" do
    text = WeatherReport.current(city: "Lima", payload: { "current" => {}, "daily" => {} })

    assert_includes text, "Lima"
    assert_includes text, "?"
  end
end
