require "test_helper"

class MdTest < ActiveSupport::TestCase
  test "escapes every character MarkdownV2 reserves" do
    assert_equal "\\_\\*\\[\\]\\(\\)\\~\\`\\>\\#\\+\\-\\=\\|\\{\\}\\.\\!", Md.escape("_*[]()~`>#+-=|{}.!")
  end

  test "keeps bold markup and escapes its contents" do
    assert_equal "*Hola\\.*", Md.render("*Hola.*")
  end

  test "keeps code markup and escapes only backticks and backslashes" do
    assert_equal "`/recordar 07:00`", Md.render("`/recordar 07:00`")
  end

  test "treats an unbalanced asterisk as literal text" do
    assert_equal "2 \\* 3", Md.render("2 * 3")
  end

  test "escapes interpolated values" do
    result = Md.render("Guardé *%{city}*.", city: "Saint-Denis (París)")

    assert_equal "Guardé *Saint\\-Denis \\(París\\)*\\.", result
  end

  test "a value cannot open a markup entity" do
    result = Md.render("Recordatorio: %{text}", text: "leer *El Quijote*_hoy_")

    assert_includes result, "\\*El Quijote\\*"
    assert_includes result, "\\_hoy\\_"
  end

  test "a value inside a code span is not over-escaped" do
    # Inside a code span, Telegram only requires backtick and backslash to be
    # escaped; anything else would print a literal, visible backslash.
    result = Md.render("Zona `%{tz}`", tz: "America/New_York")

    assert_equal "Zona `America/New_York`", result
  end

  test "a value inside a code span cannot close it early" do
    result = Md.render("Zona `%{tz}`", tz: "UTC`; DROP")

    assert_equal "Zona `UTC\\`; DROP`", result
  end

  test "renders a realistic reminder confirmation" do
    result = Md.render(
      "✅ Recordatorio *#%{id}* creado.\n🕐 %{time} · %{days}",
      id: 3, time: "07:00", days: "lun, mar"
    )

    assert_equal "✅ Recordatorio *\\#3* creado\\.\n🕐 07:00 · lun, mar", result
  end
end
