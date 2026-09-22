# Parses the shared "HH:MM <días> <resto>" argument shape used by /recordar and
# /climadiario. Days are optional and default to every day.
class ScheduleArgumentParser
  Result = Struct.new(:time_of_day, :days_of_week, :rest, :error, keyword_init: true) do
    def valid? = error.nil?
  end

  TIME = /\A([01]?\d|2[0-3]):([0-5]\d)\z/

  def self.call(args)
    time_token, rest = args.to_s.strip.split(/\s+/, 2)
    match = TIME.match(time_token.to_s)

    return Result.new(error: :missing_time) if match.nil?

    time_of_day = format("%02d:%02d", match[1].to_i, match[2].to_i)
    day_token, remainder = rest.to_s.split(/\s+/, 2)
    days = DayTokenParser.call(day_token)

    if days
      Result.new(time_of_day: time_of_day, days_of_week: days, rest: remainder.to_s.strip)
    else
      # No recognisable day token, so everything after the time is the payload.
      Result.new(time_of_day: time_of_day, days_of_week: (0..6).to_a, rest: rest.to_s.strip)
    end
  end
end
