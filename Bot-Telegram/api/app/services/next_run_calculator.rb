# Resolves the next UTC instant a schedule should fire.
#
# Schedules are expressed in the user's own timezone as a wall-clock time plus a
# set of weekdays (0 = Sunday, matching Date#wday). The result is always
# strictly after +from+, so calling it right after a delivery advances the
# schedule instead of returning the same instant again.
class NextRunCalculator
  SEARCH_WINDOW_DAYS = 8

  class InvalidTimezone < StandardError; end

  def self.call(...) = new(...).call

  def initialize(time_of_day:, days_of_week:, timezone:, from: Time.current)
    @hour, @minute = time_of_day.to_s.split(":").map(&:to_i)
    @days_of_week = Array(days_of_week).map(&:to_i)
    @zone = ActiveSupport::TimeZone[timezone.to_s]
    @from = from

    raise InvalidTimezone, "zona horaria desconocida: #{timezone}" if @zone.nil?
  end

  def call
    return nil if @days_of_week.empty?

    local_from = @from.in_time_zone(@zone)

    # Eight days covers the worst case: a schedule that runs on a single
    # weekday and whose time has already passed today.
    (0..SEARCH_WINDOW_DAYS).each do |offset|
      date = local_from.to_date + offset
      next unless @days_of_week.include?(date.wday)

      candidate = local_time_on(date)
      return candidate.utc if candidate && candidate > local_from
    end

    nil
  end

  private

  # Daylight saving transitions can skip the requested wall-clock hour entirely.
  # When that happens the reminder fires an hour later rather than being lost.
  def local_time_on(date)
    @zone.local(date.year, date.month, date.day, @hour, @minute)
  rescue TZInfo::PeriodNotFound
    @zone.local(date.year, date.month, date.day, (@hour + 1) % 24, @minute)
  end
end
