require "test_helper"

# Inline buttons send callback queries rather than messages. These cover the
# whole button surface: done, snooze, pause and resume.
class TelegramCallbackTest < ActiveSupport::TestCase
  class FakeWeather
    def geocode(_name) = raise("no debería consultarse el clima en un callback")
    def current(**) = raise("no debería consultarse el clima en un callback")
  end

  setup do
    @bot_user = build_bot_user(telegram_id: 4242, chat_id: 4242)
    @reminder = @bot_user.reminders.create!(
      kind: "text", message: "Tomar agua", time_of_day: "07:00", days_of_week: (0..6).to_a
    )
  end

  def delivery(scheduled_for: 1.hour.ago, acknowledged_at: nil)
    @reminder.deliveries.create!(
      bot_user: @bot_user, status: "sent", body: "Tomar agua",
      scheduled_for: scheduled_for, sent_at: scheduled_for, acknowledged_at: acknowledged_at
    )
  end

  def press(data, telegram_id: 4242)
    TelegramUpdateProcessor.call({
      "callback_query" => {
        "id" => "cb-1",
        "from" => { "id" => telegram_id, "first_name" => "Jorge" },
        "message" => { "chat" => { "id" => telegram_id } },
        "data" => data
      }
    }, weather: FakeWeather.new)
  end

  test "carries the query id so n8n can dismiss the spinner" do
    reply = press("done:#{delivery.id}")

    assert_equal "cb-1", reply.to_h[:callback_query_id]
    assert_equal "Listo", reply.to_h[:callback_text]
    assert_equal "MarkdownV2", reply.to_h[:parse_mode]
  end

  test "marks a delivery as done" do
    target = delivery
    reply = press("done:#{target.id}")

    assert_not_nil target.reload.acknowledged_at
    assert_includes reply.text, "Hecho"
  end

  test "counts a streak of consecutive acknowledgements" do
    3.times { |i| delivery(scheduled_for: (i + 2).days.ago, acknowledged_at: (i + 2).days.ago) }
    target = delivery

    reply = press("done:#{target.id}")

    assert_includes reply.text, "*4*"
  end

  test "a missed day breaks the streak" do
    delivery(scheduled_for: 3.days.ago, acknowledged_at: 3.days.ago)
    delivery(scheduled_for: 2.days.ago, acknowledged_at: nil)
    target = delivery

    reply = press("done:#{target.id}")

    assert_includes reply.text, "Hecho"
    assert_not_includes reply.text, "seguidos"
  end

  test "snoozing schedules a fresh delivery in the future" do
    target = delivery

    reply = press("snooze:#{target.id}:10")
    snoozed = Delivery.pending.last

    assert_includes reply.text, "10 minutos"
    assert_in_delta 10.minutes.from_now.to_i, snoozed.scheduled_for.to_i, 5
    assert_equal target.body, snoozed.body
  end

  test "a snoozed delivery is not dispatched before its time" do
    press("snooze:#{delivery.id}:10")

    ready_now = DispatchService.new(weather: FakeWeather.new, now: Time.current).collect
    ready_later = DispatchService.new(weather: FakeWeather.new, now: 11.minutes.from_now).collect

    assert_equal 0, ready_now.size
    assert_equal 1, ready_later.size
  end

  test "snoozing without a duration falls back to ten minutes" do
    press("snooze:#{delivery.id}")

    assert_in_delta 10.minutes.from_now.to_i, Delivery.pending.last.scheduled_for.to_i, 5
  end

  test "pauses and resumes from a button" do
    assert_includes press("pause:#{@reminder.id}").text, "pausado"
    assert_not @reminder.reload.active?
    assert_nil @reminder.next_run_at

    assert_includes press("resume:#{@reminder.id}").text, "reactivado"
    assert @reminder.reload.active?
    assert_not_nil @reminder.next_run_at
  end

  test "refuses to act on another user's delivery" do
    target = delivery

    reply = press("done:#{target.id}", telegram_id: 9999)

    assert_includes reply.text, "ya no está disponible"
    assert_nil target.reload.acknowledged_at
  end

  test "refuses to pause another user's reminder" do
    press("pause:#{@reminder.id}", telegram_id: 9999)

    assert @reminder.reload.active?
  end

  test "handles an unknown action without blowing up" do
    assert_includes press("bailar:1").text, "ya no está disponible"
  end

  test "handles a vanished delivery" do
    assert_includes press("done:999999").text, "ya no está disponible"
  end
end
