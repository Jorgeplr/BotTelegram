require "test_helper"

class ScheduleArgumentParserTest < ActiveSupport::TestCase
  test "splits time, days and message" do
    result = ScheduleArgumentParser.call("07:00 L-V Tomar agua")

    assert result.valid?
    assert_equal "07:00", result.time_of_day
    assert_equal [1, 2, 3, 4, 5], result.days_of_week
    assert_equal "Tomar agua", result.rest
  end

  test "defaults to every day when no day token is present" do
    result = ScheduleArgumentParser.call("21:30 Estirar espalda")

    assert_equal (0..6).to_a, result.days_of_week
    assert_equal "Estirar espalda", result.rest
  end

  test "pads a single digit hour" do
    assert_equal "07:05", ScheduleArgumentParser.call("7:05 diario Algo").time_of_day
  end

  test "accepts a time with no message" do
    result = ScheduleArgumentParser.call("06:30")

    assert result.valid?
    assert_equal "", result.rest
  end

  test "reports a missing time" do
    assert_equal :missing_time, ScheduleArgumentParser.call("mañana temprano").error
    assert_equal :missing_time, ScheduleArgumentParser.call("25:00 diario X").error
  end
end
