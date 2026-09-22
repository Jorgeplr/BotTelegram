require "strscan"

# Builds MarkdownV2 text for Telegram.
#
# MarkdownV2 reserves eighteen characters, and Telegram rejects the whole
# message with a 400 if any of them appears unescaped. Since reminder text is
# written by users, a single "_" or "." in it used to be enough to lose the
# message.
#
# Templates are written in plain Spanish with two bits of markup: *bold* and
# `code`. Everything else is escaped automatically. Values interpolated through
# %{placeholders} are always escaped, so user content can never open or close
# an entity.
module Md
  SPECIAL = /[_*\[\]()~`>#+\-=|{}.!\]/
  INSIDE_CODE = /[`\]/
  PLACEHOLDER = /%\{(\w+)\}/

  # A marker no user can type, used to protect placeholders while the
  # surrounding template is escaped.
  SENTINEL = "\u0000".freeze

  def self.escape(text)
    text.to_s.gsub(SPECIAL) { |char| "\#{char}" }
  end

  def self.render(template, values = {})
    keys = []
    protected_template = template.to_s.gsub(PLACEHOLDER) do
      keys << Regexp.last_match(1).to_sym
      "#{SENTINEL}#{keys.length - 1}#{SENTINEL}"
    end

    rendered = markup(protected_template)

    rendered.gsub(/#{SENTINEL}(\d+)#{SENTINEL}/) do
      key = keys[Regexp.last_match(1).to_i]
      escape(values.fetch(key))
    end
  end

  # Escapes everything except balanced *bold* and `code` spans, which are kept
  # as markup with their contents escaped.
  def self.markup(text)
    scanner = StringScanner.new(text.to_s)
    out = +""

    until scanner.eos?
      if (code = scanner.scan(/`[^`\n]*`/))
        out << "`" << code[1..-2].gsub(INSIDE_CODE) { |char| "\#{char}" } << "`"
      elsif (bold = scanner.scan(/\*[^*\n]+\*/))
        out << "*" << escape(bold[1..-2]) << "*"
      else
        out << escape(scanner.getch)
      end
    end

    out
  end
end
