require "strscan"

# Builds MarkdownV2 text for Telegram.
#
# MarkdownV2 reserves eighteen characters, and Telegram rejects the whole
# message with a 400 if any of them appears unescaped outside markup. Inside a
# `code` entity, only backtick and backslash need — and may usefully — be
# escaped; escaping anything else there just prints a stray backslash, since
# Telegram does not interpret escapes inside code. So escaping is
# context-aware: what a *bold* span or plain text requires is stricter than
# what a `code` span requires.
#
# Templates are written in plain Spanish with two bits of markup: *bold* and
# `code`. Everything else, and every %{placeholder} value, is escaped for
# whichever context it appears in, so user content can never open, close, or
# break out of an entity.
module Md
  SPECIAL = /[_*\[\]()~`>#+\-=|{}.!\\]/
  CODE_SPECIAL = /[`\\]/
  PLACEHOLDER = /%\{(\w+)\}/

  def self.escape(text)
    text.to_s.gsub(SPECIAL) { |char| "\\#{char}" }
  end

  def self.escape_code(text)
    text.to_s.gsub(CODE_SPECIAL) { |char| "\\#{char}" }
  end

  def self.render(template, values = {})
    scanner = StringScanner.new(template.to_s)
    out = +""

    until scanner.eos?
      if (code = scanner.scan(/`[^`\n]*`/))
        out << "`" << interpolate(code[1..-2], values, :escape_code) << "`"
      elsif (bold = scanner.scan(/\*[^*\n]+\*/))
        out << "*" << interpolate(bold[1..-2], values, :escape) << "*"
      elsif scanner.scan(PLACEHOLDER)
        out << escape(values.fetch(scanner[1].to_sym))
      else
        out << escape(scanner.getch)
      end
    end

    out
  end

  # Walks a span's raw content (the inside of a `code` or *bold* pair, or the
  # top level) substituting placeholders and escaping literal text with the
  # escaper appropriate to that context.
  def self.interpolate(text, values, escaper)
    scanner = StringScanner.new(text)
    out = +""

    until scanner.eos?
      out <<
        if scanner.scan(PLACEHOLDER)
          public_send(escaper, values.fetch(scanner[1].to_sym))
        else
          public_send(escaper, scanner.getch)
        end
    end

    out
  end
  private_class_method :interpolate
end
