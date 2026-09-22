# Every user-facing string the bot can send, already rendered as MarkdownV2.
#
# Nothing here interpolates user content directly: values travel through
# Md.render placeholders so they are always escaped.
module BotMessages
  HELP = Md.render(<<~TEXT)
    *Comandos disponibles*

    🌤️ *Clima*
    /clima — clima actual en tu ciudad guardada
    /clima Guayaquil — clima en otra ciudad
    /pronostico — pronóstico de 3 días
    /ciudad Quito — guarda tu ciudad por defecto

    ⏰ *Recordatorios*
    /recordar 07:00 L-V Tomar agua
    /climadiario 06:30 — reporte de clima cada día
    /recordatorios — lista con sus IDs
    /pausar 3 — deja de enviar el recordatorio 3
    /reanudar 3 — vuelve a activarlo
    /borrar 3 — elimina el recordatorio 3

    ⚙️ *Ajustes*
    /zona America/Guayaquil — tu zona horaria
    /cancelar — cancela lo que estemos configurando
    /ayuda — muestra esto

    *Días aceptados:* L M X J V S D, rangos como L-V,
    o las palabras diario, finde, semana.
  TEXT

  ASK_CITY = Md.render("¿En qué ciudad estás? Escríbela y la guardo (por ejemplo: *Guayaquil*).")
  UNKNOWN_COMMAND = Md.render("No conozco ese comando. Escribe /ayuda para ver la lista.")
  NO_CITY = Md.render("Todavía no sé dónde estás. Usa */ciudad Guayaquil* o escribe /clima Quito.")
  NOTHING_TO_CANCEL = Md.render("No hay nada pendiente que cancelar.")
  CANCELLED = Md.render("Listo, lo dejamos así.")
  WEATHER_UNAVAILABLE = Md.render("⚠️ El servicio de clima no respondió. Intenta en un minuto.")

  RECORDAR_USAGE = Md.render(<<~TEXT)
    Formato: `/recordar HH:MM <días> <mensaje>`

    Ejemplos:
    `/recordar 07:00 L-V Tomar agua`
    `/recordar 21:30 diario Estirar espalda`
    `/recordar 09:00 S Llamar a mamá`
  TEXT

  CLIMADIARIO_USAGE = Md.render(
    "Indica la hora así: `/climadiario 06:30` (opcionalmente los días: `/climadiario 06:30 L-V`)."
  )

  def self.welcome(name)
    Md.render(
      "¡Hola, %{name}! 👋\n\nSoy tu bot de clima y rutinas. Escribe /ayuda cuando quieras ver todo lo que puedo hacer.",
      name: name
    )
  end

  def self.city_saved(label, timezone)
    Md.render(
      "📍 Guardé *%{city}* como tu ciudad y ajusté tu zona horaria a `%{tz}`.\n\nPrueba con /clima.",
      city: label, tz: timezone
    )
  end

  def self.reminder_created(reminder)
    local = reminder.next_run_at&.in_time_zone(reminder.timezone)

    Md.render(
      "✅ Recordatorio *#%{id}* creado.\n🕐 %{time} · %{days}\n➡️ Próximo envío: %{when} (%{tz})",
      id: reminder.id,
      time: reminder.time_of_day,
      days: reminder.human_days,
      when: local ? local.strftime("%d/%m a las %H:%M") : "pronto",
      tz: reminder.timezone
    )
  end

  def self.daily_weather_created(city, reminder)
    Md.render(
      "🌤️ Te enviaré el clima de *%{city}* %{days} a las %{time}.",
      city: city, days: reminder.human_days, time: reminder.time_of_day
    ) + "\n\n" + reminder_created(reminder)
  end

  def self.reminder_list(reminders)
    if reminders.empty?
      return Md.render("No tienes recordatorios todavía. Crea uno con:\n`/recordar 07:00 L-V Tomar agua`")
    end

    body = reminders.map { |reminder| reminder_line(reminder) }.join("\n\n")

    Md.render("⏰ *Tus recordatorios*\n\n") + body +
      Md.render("\n\nPáusalos con /pausar <id> o bórralos con /borrar <id>.")
  end

  def self.reminder_line(reminder)
    Md.render(
      "*#%{id}*%{status} · %{time} · %{days}\n   %{content}",
      id: reminder.id,
      status: reminder.active? ? "" : " (pausado)",
      time: reminder.time_of_day,
      days: reminder.human_days,
      content: reminder.weather? ? "🌤️ Reporte de clima" : reminder.message.to_s
    )
  end

  def self.deleted(id)
    Md.render("🗑️ Recordatorio *#%{id}* eliminado.", id: id)
  end

  def self.not_found(id)
    Md.render("No encontré el recordatorio *#%{id}* entre los tuyos.", id: id)
  end

  def self.delete_usage
    Md.render("Dime cuál borrar: `/borrar 3`. Usa /recordatorios para ver los IDs.")
  end

  def self.pause_usage(command)
    Md.render("Dime cuál: `/%{command} 3`. Usa /recordatorios para ver los IDs.", command: command)
  end

  def self.paused(reminder)
    Md.render("⏸️ Recordatorio *#%{id}* pausado. Reanúdalo con /reanudar %{id}.", id: reminder.id)
  end

  def self.already_paused(reminder)
    Md.render("El recordatorio *#%{id}* ya estaba pausado.", id: reminder.id)
  end

  def self.resumed(reminder)
    local = reminder.next_run_at&.in_time_zone(reminder.timezone)

    Md.render(
      "▶️ Recordatorio *#%{id}* reactivado.\n➡️ Próximo envío: %{when} (%{tz})",
      id: reminder.id,
      when: local ? local.strftime("%d/%m a las %H:%M") : "pronto",
      tz: reminder.timezone
    )
  end

  def self.already_active(reminder)
    Md.render("El recordatorio *#%{id}* ya estaba activo.", id: reminder.id)
  end

  def self.timezone_current(timezone)
    Md.render(
      "Tu zona horaria actual es `%{tz}`.\nCámbiala así: `/zona America/Guayaquil`.",
      tz: timezone
    )
  end

  def self.timezone_invalid(value)
    Md.render(
      "`%{tz}` no es una zona horaria válida. Usa el formato IANA, por ejemplo `America/Guayaquil`.",
      tz: value
    )
  end

  def self.timezone_updated(timezone)
    Md.render("🕐 Zona horaria actualizada a `%{tz}`. Ajusté tus recordatorios.", tz: timezone)
  end

  def self.city_not_found(detail)
    Md.render("🔍 %{detail}. Revisa la escritura e intenta de nuevo.", detail: detail)
  end

  def self.validation_error(record)
    Md.render("⚠️ %{errors}", errors: record.errors.full_messages.to_sentence)
  end

  def self.acknowledged(streak)
    return Md.render("✅ ¡Hecho!") if streak < 2

    Md.render("✅ ¡Hecho! Llevas *%{streak}* seguidos.", streak: streak)
  end

  def self.snoozed(minutes, at)
    Md.render(
      "⏰ Te lo recuerdo en %{minutes} minutos (%{at}).",
      minutes: minutes, at: at.strftime("%H:%M")
    )
  end

  def self.stale_callback
    Md.render("Ese mensaje ya no está disponible.")
  end

  def self.daily_weather_report(body)
    Md.render("☀️ *Tu reporte de hoy*\n\n") + body
  end
end
