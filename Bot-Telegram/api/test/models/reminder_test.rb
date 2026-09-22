require "test_helper"

class ReminderTest < ActiveSupport::TestCase
  setup do
    @bot_user = build_bot_user
  end

  test "computes next_run_at on save" do
    reminder = @bot_user.reminders.create!(
      kind: "text", message: "Tomar agua",
      time_of_day: "07:00", days_of_week: [1, 2, 3, 4, 5]
    )

    assert_not_nil reminder.next_run_at
    assert reminder.next_run_at > Time.current
    assert_includes [1, 2, 3, 4, 5], reminder.next_run_at.in_time_zone(reminder.timezone).wday
  end

  test "inherits the timezone from its user" do
    reminder = @bot_user.reminders.create!(
      kind: "text", message: "x", time_of_day: "07:00", days_of_week: [1]
    )

    assert_equal "America/Guayaquil", reminder.timezone
  end

  test "requires a valid time format" do
    reminder = @bot_user.reminders.new(kind: "text", message: "x", time_of_day: "7am", days_of_week: [1])

    assert_not reminder.valid?
    assert_includes reminder.errors[:time_of_day].to_sentence, "HH:MM"
  end

  test "requires at least one day" do
    reminder = @bot_user.reminders.new(kind: "text", message: "x", time_of_day: "07:00", days_of_week: [])

    assert_not reminder.valid?
  end

  test "rejects out of range days" do
    reminder = @bot_user.reminders.new(kind: "text", message: "x", time_of_day: "07:00", days_of_week: [9])

    assert_not reminder.valid?
  end

  test "text reminders need a message but weather ones do not" do
    assert_not @bot_user.reminders.new(kind: "text", time_of_day: "07:00", days_of_week: [1]).valid?
    assert @bot_user.reminders.new(kind: "weather", time_of_day: "07:00", days_of_week: [1]).valid?
  end

  test "clears next_run_at when deactivated" do
    reminder = @bot_user.reminders.create!(
      kind: "text", message: "x", time_of_day: "07:00", days_of_week: [1]
    )
    reminder.update!(active: false)

    assert_nil reminder.next_run_at
  end

  test "human_days summarises a full week" do
    reminder = @bot_user.reminders.create!(
      kind: "text", message: "x", time_of_day: "07:00", days_of_week: (0..6).to_a
    )

    assert_equal "todos los días", reminder.human_days
  end
end
