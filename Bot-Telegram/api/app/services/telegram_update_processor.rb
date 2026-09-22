# Turns a raw Telegram update into the reply n8n should send back.
#
# This is the only place that knows what a command means. n8n forwards the
# update untouched and sends whatever comes out, so all behaviour stays in
# version control and under test.
class TelegramUpdateProcessor
  Reply = Struct.new(:chat_id, :text, :callback_query_id, :callback_text, keyword_init: true) do
    def to_h
      payload = { chat_id: chat_id, text: text, parse_mode: "MarkdownV2" }
      payload[:callback_query_id] = callback_query_id if callback_query_id.present?
      payload[:callback_text] = callback_text if callback_text.present?
      payload
    end
  end

  def self.call(update, **kwargs) = new(update, **kwargs).call

  def initialize(update, weather: WeatherService.new)
    @update = update.to_h.deep_stringify_keys
    @weather = weather
    @locations = LocationResolver.new(weather: weather)
  end

  def call
    callback = @update["callback_query"]
    return process_callback(callback) if callback.present?

    message = @update["message"] || @update["edited_message"]
    return nil if message.blank?

    chat_id = message.dig("chat", "id")
    return nil if chat_id.blank?

    @bot_user = upsert_bot_user(message["from"], chat_id)

    reply(chat_id, route(message["text"].to_s))
  rescue WeatherService::NotFound => e
    reply(chat_id, BotMessages.city_not_found(e.message))
  rescue WeatherService::Error => e
    Rails.logger.warn("[weather] #{e.message}")
    reply(chat_id, BotMessages::WEATHER_UNAVAILABLE)
  end

  private

  def route(text)
    command = CommandParser.call(text)

    return handle_conversation(text) if command.nil? && pending_conversation?
    return BotMessages::UNKNOWN_COMMAND if command.nil?

    case command.name
    when "start" then handle_start
    when "ayuda" then BotMessages::HELP
    when "ciudad" then handle_city(command.args)
    when "clima" then handle_weather(command.args)
    when "pronostico" then handle_forecast(command.args)
    when "recordar" then handle_create_reminder(command.args)
    when "recordatorios" then BotMessages.reminder_list(@bot_user.reminders.order(:id))
    when "borrar" then handle_delete_reminder(command.args)
    when "pausar" then handle_pause(command.args)
    when "reanudar" then handle_resume(command.args)
    when "climadiario" then handle_daily_weather(command.args)
    when "zona" then handle_timezone(command.args)
    when "cancelar" then handle_cancel
    else BotMessages::UNKNOWN_COMMAND
    end
  end

  # --- callbacks ----------------------------------------------------------

  # Inline buttons arrive as callback queries rather than messages. The reply
  # carries the query id so n8n can dismiss the spinner on the button.
  def process_callback(callback)
    chat_id = callback.dig("message", "chat", "id")
    return nil if chat_id.blank?

    @bot_user = upsert_bot_user(callback["from"], chat_id)
    action, first, second = callback["data"].to_s.split(":")

    text =
      case action
      when "done" then handle_done(first)
      when "snooze" then handle_snooze(first, second)
      when "pause" then handle_pause(first)
      when "resume" then handle_resume(first)
      else BotMessages.stale_callback
      end

    Reply.new(
      chat_id: chat_id,
      text: text,
      callback_query_id: callback["id"],
      callback_text: "Listo"
    )
  end

  def handle_done(delivery_id)
    delivery = @bot_user.deliveries.find_by(id: delivery_id)
    return BotMessages.stale_callback if delivery.nil?

    delivery.acknowledge!
    BotMessages.acknowledged(delivery.reminder.current_streak)
  end

  def handle_snooze(delivery_id, minutes)
    delivery = @bot_user.deliveries.find_by(id: delivery_id)
    return BotMessages.stale_callback if delivery.nil?

    minutes = minutes.presence || Delivery::DEFAULT_SNOOZE_MINUTES
    delivery.acknowledge!

    BotMessages.snoozed(minutes, delivery.snooze!(minutes))
  end

  # --- commands -----------------------------------------------------------

  def handle_start
    return BotMessages.welcome(@bot_user.display_name) + "\n\n" + BotMessages::HELP if @bot_user.located?

    ConversationState.start!(@bot_user, "awaiting_city")
    BotMessages.welcome(@bot_user.display_name) + "\n\n" + BotMessages::ASK_CITY
  end

  def handle_city(args)
    return BotMessages::ASK_CITY if args.blank?

    save_city(args)
  end

  def handle_weather(args)
    location = @locations.call(@bot_user, args)
    payload = @weather.current(
      latitude: location.latitude,
      longitude: location.longitude,
      timezone: location.timezone || "auto"
    )

    WeatherReport.current(city: location.label, payload: payload)
  rescue LocationResolver::MissingCity
    BotMessages::NO_CITY
  end

  def handle_forecast(args)
    location = @locations.call(@bot_user, args)
    payload = @weather.forecast(
      latitude: location.latitude,
      longitude: location.longitude,
      timezone: location.timezone || "auto"
    )

    WeatherReport.forecast(city: location.label, payload: payload)
  rescue LocationResolver::MissingCity
    BotMessages::NO_CITY
  end

  def handle_create_reminder(args)
    parsed = ScheduleArgumentParser.call(args)
    return BotMessages::RECORDAR_USAGE if !parsed.valid? || parsed.rest.blank?

    reminder = @bot_user.reminders.new(
      kind: "text",
      message: parsed.rest,
      time_of_day: parsed.time_of_day,
      days_of_week: parsed.days_of_week,
      timezone: @bot_user.timezone
    )

    return BotMessages.validation_error(reminder) unless reminder.save

    BotMessages.reminder_created(reminder)
  end

  def handle_daily_weather(args)
    return BotMessages::NO_CITY unless @bot_user.located?

    parsed = ScheduleArgumentParser.call(args)
    return BotMessages::CLIMADIARIO_USAGE unless parsed.valid?

    reminder = @bot_user.reminders.new(
      kind: "weather",
      title: "Reporte de clima",
      time_of_day: parsed.time_of_day,
      days_of_week: parsed.days_of_week,
      timezone: @bot_user.timezone
    )

    return BotMessages.validation_error(reminder) unless reminder.save

    BotMessages.daily_weather_created(@bot_user.city, reminder)
  end

  def handle_delete_reminder(args)
    reminder = find_own_reminder(args)
    return BotMessages.delete_usage if reminder == :missing_id
    return BotMessages.not_found(args.to_s[/\d+/]) if reminder.nil?

    id = reminder.id
    reminder.destroy
    BotMessages.deleted(id)
  end

  def handle_pause(args)
    reminder = find_own_reminder(args)
    return BotMessages.pause_usage("pausar") if reminder == :missing_id
    return BotMessages.not_found(args.to_s[/\d+/]) if reminder.nil?
    return BotMessages.already_paused(reminder) unless reminder.active?

    reminder.update!(active: false)
    BotMessages.paused(reminder)
  end

  def handle_resume(args)
    reminder = find_own_reminder(args)
    return BotMessages.pause_usage("reanudar") if reminder == :missing_id
    return BotMessages.not_found(args.to_s[/\d+/]) if reminder.nil?
    return BotMessages.already_active(reminder) if reminder.active?

    reminder.update!(active: true)
    BotMessages.resumed(reminder)
  end

  def handle_timezone(args)
    return BotMessages.timezone_current(@bot_user.timezone) if args.blank?

    zone = args.strip
    return BotMessages.timezone_invalid(zone) if ActiveSupport::TimeZone[zone].nil?

    @bot_user.update!(timezone: zone)
    resync_reminders!

    BotMessages.timezone_updated(zone)
  end

  def handle_cancel
    state = @bot_user.conversation_state
    return BotMessages::NOTHING_TO_CANCEL if state.nil?

    state.destroy
    BotMessages::CANCELLED
  end

  # --- wizard -------------------------------------------------------------

  def pending_conversation?
    state = @bot_user.conversation_state
    return false if state.nil?

    if state.expired?
      state.destroy
      return false
    end

    true
  end

  def handle_conversation(text)
    state = @bot_user.conversation_state

    case state.step
    when "awaiting_city"
      response = save_city(text)
      state.destroy
      response
    else
      state.destroy
      BotMessages::UNKNOWN_COMMAND
    end
  end

  # --- helpers ------------------------------------------------------------

  # Returns the reminder, nil when the id belongs to somebody else, or
  # :missing_id when the command carried no number at all.
  def find_own_reminder(args)
    id = args.to_s[/\d+/]
    return :missing_id if id.blank?

    @bot_user.reminders.find_by(id: id)
  end

  def save_city(name)
    place = @weather.geocode(name)
    label = [place.name, place.country].compact.join(", ")

    @bot_user.update!(
      city: label,
      latitude: place.latitude,
      longitude: place.longitude,
      timezone: place.timezone.presence || @bot_user.timezone
    )
    resync_reminders!

    BotMessages.city_saved(label, @bot_user.timezone)
  end

  # Reminders store their own timezone so a profile change has to be pushed
  # down explicitly; otherwise existing schedules would keep firing at the old
  # local time.
  def resync_reminders!
    @bot_user.reminders.find_each do |reminder|
      reminder.update!(timezone: @bot_user.timezone)
    end
  end

  def upsert_bot_user(from, chat_id)
    from = (from || {}).to_h
    user = BotUser.find_or_initialize_by(telegram_id: from["id"] || chat_id)

    user.chat_id = chat_id
    user.username = from["username"]
    user.first_name = from["first_name"]
    user.last_seen_at = Time.current
    user.save!
    user
  end

  def reply(chat_id, text)
    Reply.new(chat_id: chat_id, text: text)
  end
end
