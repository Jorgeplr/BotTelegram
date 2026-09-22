require "test_helper"

class WeatherServiceTest < ActiveSupport::TestCase
  test "geocodes a city name" do
    stub_request(:get, /geocoding-api\.open-meteo\.com/)
      .to_return(
        status: 200,
        body: {
          results: [{
            name: "Guayaquil", country: "Ecuador",
            latitude: -2.19, longitude: -79.88, timezone: "America/Guayaquil"
          }]
        }.to_json,
        headers: { "Content-Type" => "application/json" }
      )

    place = WeatherService.new.geocode("Guayaquil")

    assert_equal "Guayaquil", place.name
    assert_equal "America/Guayaquil", place.timezone
    assert_in_delta(-2.19, place.latitude)
  end

  test "raises NotFound when there are no results" do
    stub_request(:get, /geocoding-api\.open-meteo\.com/)
      .to_return(status: 200, body: { results: [] }.to_json)

    assert_raises(WeatherService::NotFound) { WeatherService.new.geocode("Ciudad Inventada") }
  end

  test "wraps upstream failures" do
    stub_request(:get, /api\.open-meteo\.com/).to_return(status: 503, body: "")

    assert_raises(WeatherService::Error) do
      WeatherService.new.current(latitude: 0, longitude: 0)
    end
  end
end
