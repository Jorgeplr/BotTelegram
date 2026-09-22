# Every user-facing string the bot can send, in one place.
module BotMessages
  HELP = <<~TEXT.freeze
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
    /borrar 3 — elimina el recordatorio 3

    ⚙️ *Ajustes*
    /zona America/Guayaquil — tu zona horaria
    /cancelar — cancela lo que estemos configurando
    /ayuda — muestra esto

    *Días aceptados:* L M X J V S D, rangos como L-V,
    o las palabras diario, finde, semana.
  TEXT

  ASK_CITY = "¿En qué ciudad estás? Escríbela y la guardo (por ejemplo: *Guayaquil*).".freeze

  UNKNOWN_COMMAND = "No conozco ese comando. Escribe /ayuda para ver la lista.".freeze

  NO_CITY = "Todavía no sé dónde estás. Usa */ciudad Guayaquil* o escribe /clima Quito.".freeze

  NOTHING_TO_CANCEL = "No hay nada pendiente que cancelar.".freeze

  CANCELLED = "Listo, lo dejamos así.".freeze

  def self.welcome(name)
    "¡Hola, #{name}! 👋\n\nSoy tu bot de clima y rutinas. Escribe /ayuda cuando quieras ver todo lo que puedo hacer."
  end

  def self.city_saved(label, timezone)
    "📍 Guardé *#{label}* como tu ciudad y ajusté tu zona horaria a `#{timezone}`.\n\nPrueba con /clima."
  end

  def self.reminder_created(reminder)
    local = reminder.next_run_at&.in_time_zone(reminder.timezone)
    when_text = local ? local.strftime("%d/%m a las %H:%M") : "pronto"

    "✅ Recordatorio *##{reminder.id}* creado.\n🕐 #{reminder.time_of_day} · #{reminder.human_days}\n➡️ Próximo envío: #{when_text} (#{reminder.timezone})"
  end

  def self.reminder_list(reminders)
    return "No tienes recordatorios todavía. Crea uno con:\n`/recordar 07:00 L-V Tomar agua`" if reminders.empty?

    body = reminders.map do |reminder|
      status = reminder.active? ? "" : " (pausado)"
      "*##{reminder.id}*#{status} · #{reminder.time_of_day} · #{reminder.human_days}\n   #{reminder.weather? ? '🌤️ Reporte de clima' : reminder.message}"
    end.join("\n\n")

    "⏰ *Tus recordatorios*\n\n#{body}\n\nBorra uno con /borrar <id>."
  end
end
