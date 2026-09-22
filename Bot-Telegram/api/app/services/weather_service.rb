require "net/http"
require "json"

# Thin client over Open-Meteo. No API key is required, which keeps deployment to
# a single environment-free dependency.
class WeatherService
  GEOCODING_URL = "https://geocoding-api.open-meteo.com/v1/search".freeze
  FORECAST_URL = "https://api.open-meteo.com/v1/forecast".freeze
  TIMEOUT = 8

  class Error < StandardError; end
  class NotFound < Error; end

  Place = Struct.new(:name, :country, :latitude, :longitude, :timezone, keyword_init: true)

  def geocode(name)
    payload = get(GEOCODING_URL, name: name, count: 1, language: "es", format: "json")
    result = payload["results"]&.first
    raise NotFound, "no encontré la ciudad \"#{name}\"" if result.nil?

    Place.new(
      name: result["name"],
      country: result["country"],
      latitude: result["latitude"],
      longitude: result["longitude"],
      timezone: result["timezone"]
    )
  end

  def current(latitude:, longitude:, timezone: "auto")
    get(
      FORECAST_URL,
      latitude: latitude,
      longitude: longitude,
      timezone: timezone,
      current: "temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m",
      daily: "temperature_2m_max,temperature_2m_min,precipitation_probability_max,weather_code",
      forecast_days: 1
    )
  end

  def forecast(latitude:, longitude:, timezone: "auto", days: 3)
    get(
      FORECAST_URL,
      latitude: latitude,
      longitude: longitude,
      timezone: timezone,
      daily: "temperature_2m_max,temperature_2m_min,precipitation_probability_max,weather_code",
      forecast_days: days
    )
  end

  private

  def get(url, **params)
    uri = URI(url)
    uri.query = URI.encode_www_form(params)

    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: TIMEOUT, read_timeout: TIMEOUT) do |http|
      http.request(Net::HTTP::Get.new(uri))
    end

    raise Error, "Open-Meteo respondió #{response.code}" unless response.is_a?(Net::HTTPSuccess)

    JSON.parse(response.body)
  rescue JSON::ParserError => e
    raise Error, "respuesta ilegible de Open-Meteo: #{e.message}"
  rescue Timeout::Error, SystemCallError, IOError => e
    raise Error, "no pude contactar a Open-Meteo: #{e.message}"
  end
end
