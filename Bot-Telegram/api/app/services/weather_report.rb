# Renders Open-Meteo payloads as the MarkdownV2 messages the bot sends.
# Kept apart from WeatherService so formatting can be tested without HTTP.
class WeatherReport
  DAY_NAMES = %w[domingo lunes martes miércoles jueves viernes sábado].freeze

  def self.current(city:, payload:)
    current = payload.fetch("current", {})
    daily = payload.fetch("daily", {})
    code = current["weather_code"]

    lines = [
      Md.render("%{emoji} *%{city}*", emoji: WeatherCodes.emoji(code), city: city),
      Md.render("%{description}", description: WeatherCodes.describe(code)),
      Md.render("🌡️ %{temp}°C (sensación %{feels}°C)",
                temp: round(current["temperature_2m"]), feels: round(current["apparent_temperature"])),
      Md.render("💧 Humedad %{humidity}%", humidity: round(current["relative_humidity_2m"])),
      Md.render("💨 Viento %{wind} km/h", wind: round(current["wind_speed_10m"]))
    ]

    if daily["temperature_2m_max"].present?
      lines << Md.render("📈 Máx %{max}°C · 📉 Mín %{min}°C",
                         max: round(daily["temperature_2m_max"].first),
                         min: round(daily["temperature_2m_min"]&.first))
    end

    if daily["precipitation_probability_max"].present?
      lines << Md.render("☔ Probabilidad de lluvia %{rain}%",
                         rain: round(daily["precipitation_probability_max"].first))
    end

    lines.join("\n")
  end

  def self.forecast(city:, payload:)
    daily = payload.fetch("daily", {})
    dates = daily.fetch("time", [])

    lines = [Md.render("📅 *Pronóstico para %{city}*", city: city)]

    dates.each_with_index do |date, index|
      day = Date.parse(date)

      lines << Md.render(
        "*%{day}* · %{condition} · %{min}° a %{max}° · ☔ %{rain}%",
        day: "#{DAY_NAMES[day.wday].capitalize} #{day.day}/#{day.month}",
        condition: WeatherCodes.label(daily.dig("weather_code", index)),
        min: round(daily.dig("temperature_2m_min", index)),
        max: round(daily.dig("temperature_2m_max", index)),
        rain: round(daily.dig("precipitation_probability_max", index))
      )
    end

    lines.join("\n")
  end

  def self.round(value)
    return "?" if value.nil?

    value.to_f.round
  end
end
