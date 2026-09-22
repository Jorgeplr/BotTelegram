# Turns a raw Telegram update into the reply n8n should send back.
#
# This is the only place that knows what a command means. n8n forwards the
# update untouched and sends whatever text comes out, so all behaviour stays in
# version control and under test.
class TelegramUpdateProcessor
  Reply = Struct.new(:chat_id, :text, :parse_mode, keyword_init: true) do
    def to_h
      { chat_id: chat_id, text: text, parse_mode: parse_mode || "Markdown" }
    end
  end

  def self.call(update, **kwargs) = new(update, **kwargs).call

  def initialize(update, weather: WeatherService.new)
    @update = update.to_h.deep_stringify_keys
    @weather = weather
    @locations = LocationResolver.new(weather: weather)
  end

  def call
    message = @update["message"] || @update["edited_message"]
    return nil if message.blank?

    chat_id = message.dig("chat", "id")
    return nil if chat_id.blank?

    @bot_user = upsert_bot_user(message)
    text = message["text"].to_s

    reply(chat_id, route(text))
  rescue WeatherService::NotFound => e
    reply(chat_id, "🔍 #{e.message}. Revisa la escritura e intenta de nuevo.")
  rescue WeatherService::Error => e
    Rails.logger.warn("[weather] #{e.message}")
    reply(chat_id, "⚠️ El servicio de clima no respondió. Intenta en un minuto.")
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
    when "climadiario" then handle_daily_weather(command.args)
    when "zona" then handle_timezone(command.args)
    when "cancelar" then handle_cancel
    else BotMessages::UNKNOWN_COMMAND
    end
  end

  # --- commands -----------------------------------------------------------

  def handle_start
    return BotMessages.welcome(@bot_user.display_name) + "\n\n" + BotMessages::HELP if @bot_user.located?

    ConversationState.start!(@bot_user, "awaiting_city")
    "#{BotMessages.welcome(@bot_user.display_name)}\n\n#{BotMessages::ASK_CITY}"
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
    return usage_for_recordar unless parsed.valid?
    return usage_for_recordar if parsed.rest.blank?

    reminder = @bot_user.reminders.new(
      kind: "text",
      message: parsed.rest,
      time_of_day: parsed.time_of_day,
      days_of_week: parsed.days_of_week,
      timezone: @bot_user.timezone
    )

    return validation_error(reminder) unless reminder.save

    BotMessages.reminder_created(reminder)
  end

  def handle_daily_weather(args)
    return BotMessages::NO_CITY unless @bot_user.located?

    parsed = ScheduleArgumentParser.call(args)
    return "Indica la hora así: `/climadiario 06:30` (opcionalmente los días: `/climadiario 06:30 L-V`)." unless parsed.valid?

    reminder = @bot_user.reminders.new(
      kind: "weather",
      title: "Reporte de clima",
      time_of_day: parsed.time_of_day,
      days_of_week: parsed.days_of_week,
      timezone: @bot_user.timezone
    )

    return validation_error(reminder) unless reminder.save

    "🌤️ Te enviaré el clima de *#{@bot_user.city}* #{reminder.human_days} a las #{reminder.time_of_day}.\n\n#{BotMessages.reminder_created(reminder)}"
  end

  def handle_delete_reminder(args)
    id = args.to_s[/\d+/]
    return "Dime cuál borrar: `/borrar 3`. Usa /recordatorios para ver los IDs." if id.blank?

    reminder = @bot_user.reminders.find_by(id: id)
    return "No encontré el recordatorio *##{id}* entre los tuyos." if reminder.nil?

    reminder.destroy
    "🗑️ Recordatorio *##{id}* eliminado."
  end

  def handle_timezone(args)
    return "Tu zona horaria actual es `#{@bot_user.timezone}`.\nCámbiala así: `/zona America/Guayaquil`." if args.blank?

    zone = args.strip
    return "`#{zone}` no es una zona horaria válida. Usa el formato IANA, por ejemplo `America/Guayaquil`." if ActiveSupport::TimeZone[zone].nil?

    @bot_user.update!(timezone: zone)
    resync_reminders!

    "🕐 Zona horaria actualizada a `#{zone}`. Ajusté tus recordatorios."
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

  def upsert_bot_user(message)
    from = message["from"] || {}
    user = BotUser.find_or_initialize_by(telegram_id: from["id"] || message.dig("chat", "id"))

    user.chat_id = message.dig("chat", "id")
    user.username = from["username"]
    user.first_name = from["first_name"]
    user.last_seen_at = Time.current
    user.save!
    user
  end

  def usage_for_recordar
    "Formato: `/recordar HH:MM <días> <mensaje>`\n\nEjemplos:\n`/recordar 07:00 L-V Tomar agua`\n`/recordar 21:30 diario Estirar espalda`\n`/recordar 09:00 S Llamar a mamá`"
  end

  def validation_error(record)
    "⚠️ #{record.errors.full_messages.to_sentence}"
  end

  def reply(chat_id, text)
    Reply.new(chat_id: chat_id, text: text, parse_mode: "Markdown")
  end
end
