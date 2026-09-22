# Turns the day part of a /recordar command into wday integers.
#
# Accepts single letters (L M X J V S D), comma separated lists, ranges written
# with a dash, and a few Spanish keywords. Returns nil when nothing parses, so
# callers can fall back to asking the user again.
class DayTokenParser
  LETTERS = { "d" => 0, "l" => 1, "m" => 2, "x" => 3, "j" => 4, "v" => 5, "s" => 6 }.freeze

  NAMES = {
    "domingo" => 0, "dom" => 0,
    "lunes" => 1, "lun" => 1,
    "martes" => 2, "mar" => 2,
    "miercoles" => 3, "mie" => 3, "mier" => 3,
    "jueves" => 4, "jue" => 4,
    "viernes" => 5, "vie" => 5,
    "sabado" => 6, "sab" => 6
  }.freeze

  LABELS = { 0 => "dom", 1 => "lun", 2 => "mar", 3 => "mié", 4 => "jue", 5 => "vie", 6 => "sáb" }.freeze

  KEYWORDS = {
    "diario" => (0..6).to_a,
    "diariamente" => (0..6).to_a,
    "todos" => (0..6).to_a,
    "siempre" => (0..6).to_a,
    "finde" => [0, 6],
    "fin-de-semana" => [0, 6],
    "semana" => (1..5).to_a,
    "laborables" => (1..5).to_a,
    "habiles" => (1..5).to_a
  }.freeze

  def self.call(token) = new(token).call

  def initialize(token)
    @token = normalize(token)
  end

  def call
    return nil if @token.blank?
    return KEYWORDS[@token] if KEYWORDS.key?(@token)

    days = @token.split(",").flat_map { |part| expand(part) }
    return nil if days.any?(&:nil?) || days.empty?

    days.uniq.sort
  end

  private

  def normalize(token)
    token.to_s.strip.downcase
      .unicode_normalize(:nfd)
      .gsub(/\p{Mn}/, "") # strip accents so "miércoles" matches "miercoles"
      .gsub(/\s+/, "")
  end

  def expand(part)
    return [nil] if part.blank?

    if part.include?("-") && !KEYWORDS.key?(part)
      from, to = part.split("-", 2).map { |side| day_for(side) }
      return [nil] if from.nil? || to.nil?

      # Ranges wrap around the week, so V-L means Friday through Monday.
      length = (to - from) % 7
      return (0..length).map { |offset| (from + offset) % 7 }
    end

    return KEYWORDS[part] if KEYWORDS.key?(part)

    day = day_for(part)
    return [day] if day

    # A bare run of letters such as "lmv" is a common shorthand.
    letters = part.chars.map { |char| LETTERS[char] }
    letters.any?(&:nil?) ? [nil] : letters
  end

  def day_for(value)
    NAMES[value] || (value.length == 1 ? LETTERS[value] : nil)
  end
end
