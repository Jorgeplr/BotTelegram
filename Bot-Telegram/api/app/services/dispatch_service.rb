# Materialises due reminders into Delivery rows and hands the pending ones to
# n8n.
#
# Idempotency rests on two things: a unique index on
# (reminder_id, scheduled_for), and advancing next_run_at inside the same
# transaction that creates the delivery. A repeated poll therefore cannot
# duplicate a message, while a delivery n8n never confirmed stays pending and
# is handed out again on the next poll.
class DispatchService
  def initialize(weather: WeatherService.new, now: Time.current)
    @weather = weather
    @now = now
  end

  def collect
    materialize_due_reminders
    Delivery.ready(@now).includes(:bot_user, :reminder).order(:scheduled_for)
  end

  private

  def materialize_due_reminders
    Reminder.due(@now).includes(:bot_user).find_each do |reminder|
      next unless reminder.bot_user.active?

      build_delivery(reminder)
    end
  end

  def build_delivery(reminder)
    scheduled_for = reminder.next_run_at
    body = render(reminder)

    Reminder.transaction do
      reminder.deliveries.create!(
        bot_user: reminder.bot_user,
        status: "pending",
        body: body,
        scheduled_for: scheduled_for
      )

      reminder.refresh_next_run_at(from: @now)
      reminder.update_columns(
        next_run_at: reminder.next_run_at,
        last_run_at: @now,
        updated_at: @now
      )
    end
  rescue ActiveRecord::RecordNotUnique
    # Another poll already created this delivery; nothing to do.
    nil
  rescue StandardError => e
    Rails.logger.error("[dispatch] reminder #{reminder.id}: #{e.class} #{e.message}")
    # Advance the schedule anyway so one bad reminder cannot block the queue
    # by being retried every single minute.
    reminder.refresh_next_run_at(from: @now)
    reminder.update_columns(next_run_at: reminder.next_run_at, updated_at: @now)
    nil
  end

  def render(reminder)
    return reminder.message.to_s unless reminder.weather?

    user = reminder.bot_user
    payload = @weather.current(
      latitude: user.latitude.to_f,
      longitude: user.longitude.to_f,
      timezone: user.timezone
    )

    BotMessages.daily_weather_report(WeatherReport.current(city: user.city, payload: payload))
  end
end
