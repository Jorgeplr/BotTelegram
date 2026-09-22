require "test_helper"

class NextRunCalculatorTest < ActiveSupport::TestCase
  test "returns today when the time is still ahead" do
    # Wednesday 2026-09-23 at 05:00 local (UTC-5).
    from = Time.utc(2026, 9, 23, 10, 0)

    result = NextRunCalculator.call(
      time_of_day: "07:00",
      days_of_week: [3],
      timezone: "America/Guayaquil",
      from: from
    )

    assert_equal Time.utc(2026, 9, 23, 12, 0), result
  end

  test "skips to the next matching day when today's time has passed" do
    # Wednesday 2026-09-23 at 09:00 local; 07:00 already gone.
    from = Time.utc(2026, 9, 23, 14, 0)

    result = NextRunCalculator.call(
      time_of_day: "07:00",
      days_of_week: [3, 5],
      timezone: "America/Guayaquil",
      from: from
    )

    # Friday 2026-09-25 at 07:00 local.
    assert_equal Time.utc(2026, 9, 25, 12, 0), result
  end

  test "wraps a full week for a single weekday" do
    from = Time.utc(2026, 9, 23, 14, 0) # Wednesday

    result = NextRunCalculator.call(
      time_of_day: "07:00",
      days_of_week: [3],
      timezone: "America/Guayaquil",
      from: from
    )

    assert_equal Time.utc(2026, 9, 30, 12, 0), result
  end

  test "honours daylight saving shifts" do
    # Madrid leaves DST on 2026-10-25; before that it is UTC+2, after UTC+1.
    before = NextRunCalculator.call(
      time_of_day: "08:00", days_of_week: (0..6).to_a,
      timezone: "Europe/Madrid", from: Time.utc(2026, 10, 20, 12, 0)
    )
    after = NextRunCalculator.call(
      time_of_day: "08:00", days_of_week: (0..6).to_a,
      timezone: "Europe/Madrid", from: Time.utc(2026, 10, 27, 12, 0)
    )

    assert_equal 6, before.hour
    assert_equal 7, after.hour
  end

  test "returns nil without days" do
    assert_nil NextRunCalculator.call(
      time_of_day: "07:00", days_of_week: [], timezone: "UTC", from: Time.current
    )
  end

  test "rejects an unknown timezone" do
    assert_raises(NextRunCalculator::InvalidTimezone) do
      NextRunCalculator.call(time_of_day: "07:00", days_of_week: [1], timezone: "Marte/Olympus")
    end
  end
end
