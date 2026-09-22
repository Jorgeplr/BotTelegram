# WMO weather interpretation codes, translated once so both the bot replies and
# the admin panel read the same way.
module WeatherCodes
  DESCRIPTIONS = {
    0 => ["Despejado", "☀️"],
    1 => ["Mayormente despejado", "🌤️"],
    2 => ["Parcialmente nublado", "⛅"],
    3 => ["Nublado", "☁️"],
    45 => ["Niebla", "🌫️"],
    48 => ["Niebla con escarcha", "🌫️"],
    51 => ["Llovizna ligera", "🌦️"],
    53 => ["Llovizna", "🌦️"],
    55 => ["Llovizna intensa", "🌦️"],
    56 => ["Llovizna helada", "🌧️"],
    57 => ["Llovizna helada intensa", "🌧️"],
    61 => ["Lluvia ligera", "🌦️"],
    63 => ["Lluvia", "🌧️"],
    65 => ["Lluvia fuerte", "🌧️"],
    66 => ["Lluvia helada", "🌧️"],
    67 => ["Lluvia helada fuerte", "🌧️"],
    71 => ["Nieve ligera", "🌨️"],
    73 => ["Nieve", "🌨️"],
    75 => ["Nieve intensa", "❄️"],
    77 => ["Granos de nieve", "🌨️"],
    80 => ["Chubascos ligeros", "🌦️"],
    81 => ["Chubascos", "🌧️"],
    82 => ["Chubascos violentos", "⛈️"],
    85 => ["Chubascos de nieve", "🌨️"],
    86 => ["Chubascos de nieve intensos", "❄️"],
    95 => ["Tormenta eléctrica", "⛈️"],
    96 => ["Tormenta con granizo", "⛈️"],
    99 => ["Tormenta con granizo fuerte", "⛈️"]
  }.freeze

  FALLBACK = ["Condición desconocida", "🌡️"].freeze

  def self.describe(code)
    DESCRIPTIONS.fetch(code.to_i, FALLBACK).first
  end

  def self.emoji(code)
    DESCRIPTIONS.fetch(code.to_i, FALLBACK).last
  end

  def self.label(code)
    "#{emoji(code)} #{describe(code)}"
  end
end
