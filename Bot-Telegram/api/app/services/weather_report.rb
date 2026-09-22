# Renders Open-Meteo payloads as the Telegram messages the bot actually sends.
# Kept apart from WeatherService so formatting can be tested without HTTP.
class WeatherReport
  DAY_NAMES = %w[domingo lunes martes miércoles jueves viernes sábado].freeze

  def self.current(city:, payload:)
    current = payload.fetch("current", {})
    daily = payload.fetch("daily", {})
    code = current["weather_code"]

    lines = [
      "#{WeatherCodes.emoji(code)} *#{city}*",
      "#{WeatherCodes.describe(code)}",
      "🌡️ #{round(current['temperature_2m'])}°C (sensación #{round(current['apparent_temperature'])}°C)",
      "💧 Humedad #{round(current['relative_humidity_2m'])}%",
      "💨 Viento #{round(current['wind_speed_10m'])} km/h"
    ]

    if daily["temperature_2m_max"].present?
      lines << "📈 Máx #{round(daily['temperature_2m_max'].first)}°C · 📉 Mín #{round(daily['temperature_2m_min'].first)}°C"
    end

    if daily["precipitation_probability_max"].present?
      lines << "☔ Probabilidad de lluvia #{round(daily['precipitation_probability_max'].first)}%"
    end

    lines.join("\n")
  end

  def self.forecast(city:, payload:)
    daily = payload.fetch("daily", {})
    dates = daily.fetch("time", [])

    lines = ["📅 *Pronóstico para #{city}*"]

    dates.each_with_index do |date, index|
      day = Date.parse(date)
      lines << [
        "*#{DAY_NAMES[day.wday].capitalize} #{day.day}/#{day.month}*",
        "#{WeatherCodes.label(daily.dig('weather_code', index))}",
        "#{round(daily.dig('temperature_2m_min', index))}° a #{round(daily.dig('temperature_2m_max', index))}°",
        "☔ #{round(daily.dig('precipitation_probability_max', index))}%"
      ].join(" · ")
    end

    lines.join("\n")
  end

  def self.round(value)
    return "?" if value.nil?

    value.to_f.round
  end
end
