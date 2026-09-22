require "test_helper"

class DispatchServiceTest < ActiveSupport::TestCase
  class FakeWeather
    def current(**)
      {
        "current" => { "temperature_2m" => 27, "apparent_temperature" => 29,
                       "relative_humidity_2m" => 80, "weather_code" => 0, "wind_speed_10m" => 8 },
        "daily" => { "temperature_2m_max" => [30], "temperature_2m_min" => [22],
                     "precipitation_probability_max" => [10], "weather_code" => [0] }
      }
    end
  end

  setup do
    @bot_user = build_bot_user
    @now = Time.utc(2026, 9, 23, 12, 0)
  end

  def create_reminder(**attrs)
    reminder = @bot_user.reminders.create!({
      kind: "text", message: "Tomar agua",
      time_of_day: "07:00", days_of_week: (0..6).to_a
    }.merge(attrs))
    reminder
  end

  def collect(now: @now)
    DispatchService.new(weather: FakeWeather.new, now: now).collect
  end

  test "materialises a due reminder into a pending delivery" do
    reminder = create_reminder
    reminder.update_columns(next_run_at: @now - 1.minute)

    deliveries = collect

    assert_equal 1, deliveries.size
    assert_equal "Tomar agua", deliveries.first.body
    assert_equal "pending", deliveries.first.status
  end

  test "advances the schedule so a second poll does not duplicate" do
    reminder = create_reminder
    reminder.update_columns(next_run_at: @now - 1.minute)

    collect
    before = Delivery.count
    collect

    assert_equal before, Delivery.count
    assert reminder.reload.next_run_at > @now
  end

  test "keeps handing back deliveries n8n never confirmed" do
    reminder = create_reminder
    reminder.update_columns(next_run_at: @now - 1.minute)

    collect
    assert_equal 1, collect.size
  end

  test "stops returning a delivery once it is marked sent" do
    reminder = create_reminder
    reminder.update_columns(next_run_at: @now - 1.minute)

    collect.first.mark_sent!

    assert_equal 0, collect.size
  end

  test "ignores reminders that are not due yet" do
    create_reminder.update_columns(next_run_at: @now + 1.hour)

    assert_equal 0, collect.size
  end

  test "ignores reminders of deactivated users" do
    reminder = create_reminder
    reminder.update_columns(next_run_at: @now - 1.minute)
    @bot_user.update!(active: false)

    assert_equal 0, collect.size
  end

  test "renders weather reminders with live conditions" do
    reminder = create_reminder(kind: "weather", message: nil, title: "Reporte")
    reminder.update_columns(next_run_at: @now - 1.minute)

    body = collect.first.body

    assert_includes body, "Guayaquil"
    assert_includes body, "27°C"
  end
end
