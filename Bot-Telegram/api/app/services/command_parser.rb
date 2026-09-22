# Splits an incoming Telegram message into a command name and its argument
# string. Returns nil for anything that is not a command, which lets the
# processor route free text to an in-progress wizard instead.
class CommandParser
  Command = Struct.new(:name, :args, keyword_init: true) do
    def arg_tokens(limit = -1)
      args.to_s.split(/\s+/, limit)
    end
  end

  ALIASES = {
    "help" => "ayuda",
    "comandos" => "ayuda",
    "weather" => "clima",
    "tiempo" => "clima",
    "forecast" => "pronostico",
    "remind" => "recordar",
    "recordarme" => "recordar",
    "lista" => "recordatorios",
    "list" => "recordatorios",
    "eliminar" => "borrar",
    "delete" => "borrar",
    "timezone" => "zona",
    "zonahoraria" => "zona",
    "cancel" => "cancelar",
    "clima_diario" => "climadiario",
    "pause" => "pausar",
    "resume" => "reanudar",
    "activar" => "reanudar",
    "climadiario" => "climadiario"
  }.freeze

  def self.call(text)
    stripped = text.to_s.strip
    return nil unless stripped.start_with?("/")

    token, rest = stripped[1..].split(/\s+/, 2)
    return nil if token.blank?

    # Telegram appends @BotName when a command is used inside a group.
    name = normalize(token.split("@").first)

    Command.new(name: ALIASES.fetch(name, name), args: rest.to_s.strip)
  end

  def self.normalize(value)
    value.to_s.downcase.unicode_normalize(:nfd).gsub(/\p{Mn}/, "")
  end
end
