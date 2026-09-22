# Decides which coordinates a weather command should use: an explicit city
# argument wins, otherwise the one saved on the user's profile.
class LocationResolver
  Location = Struct.new(:label, :latitude, :longitude, :timezone, keyword_init: true)

  class MissingCity < StandardError; end

  def initialize(weather: WeatherService.new)
    @weather = weather
  end

  def call(bot_user, city_argument)
    if city_argument.present?
      place = @weather.geocode(city_argument)
      return Location.new(
        label: [place.name, place.country].compact.join(", "),
        latitude: place.latitude,
        longitude: place.longitude,
        timezone: place.timezone
      )
    end

    raise MissingCity if !bot_user.located?

    Location.new(
      label: bot_user.city,
      latitude: bot_user.latitude.to_f,
      longitude: bot_user.longitude.to_f,
      timezone: bot_user.timezone
    )
  end
end
