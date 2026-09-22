require "test_helper"

class TelegramUpdateProcessorTest < ActiveSupport::TestCase
  # A hand-rolled stub keeps these tests focused on routing rather than HTTP.
  class FakeWeather
    attr_reader :calls

    def initialize(place: nil)
      @place = place || WeatherService::Place.new(
        name: "Guayaquil", country: "Ecuador",
        latitude: -2.19, longitude: -79.88, timezone: "America/Guayaquil"
      )
      @calls = []
    end

    def geocode(name)
      @calls << [:geocode, name]
      raise WeatherService::NotFound, "no encontré la ciudad \"#{name}\"" if name.to_s.downcase.include?("inventada")

      @place
    end

    def current(**args)
      @calls << [:current, args]
      {
        "current" => { "temperature_2m" => 27, "apparent_temperature" => 29,
                       "relative_humidity_2m" => 80, "weather_code" => 0, "wind_speed_10m" => 8 },
        "daily" => { "temperature_2m_max" => [30], "temperature_2m_min" => [22],
                     "precipitation_probability_max" => [10], "weather_code" => [0] }
      }
    end

    def forecast(**args)
      @calls << [:forecast, args]
      { "daily" => { "time" => ["2026-09-23"], "temperature_2m_max" => [30],
                     "temperature_2m_min" => [22], "precipitation_probability_max" => [10],
                     "weather_code" => [0] } }
    end
  end

  def update_with(text, telegram_id: 4242)
    {
      "message" => {
        "chat" => { "id" => telegram_id },
        "from" => { "id" => telegram_id, "first_name" => "Jorge", "username" => "jorgeplr" },
        "text" => text
      }
    }
  end

  def process(text, **kwargs)
    TelegramUpdateProcessor.call(update_with(text, **kwargs), weather: FakeWeather.new)
  end

  test "creates the user on first contact and asks for a city" do
    reply = process("/start")

    assert_equal 1, BotUser.count
    assert_includes reply.text, "Jorge"
    assert_includes reply.text, "ciudad"
    assert_equal "awaiting_city", BotUser.first.conversation_state.step
  end

  test "free text answers the pending city question" do
    process("/start")
    reply = process("Guayaquil")

    user = BotUser.first
    assert_equal "Guayaquil, Ecuador", user.city
    assert_equal "America/Guayaquil", user.timezone
    assert_nil user.conversation_state
    assert_includes reply.text, "Guayaquil"
  end

  test "reports the weather for the saved city" do
    process("/start")
    process("Guayaquil")

    reply = process("/clima")

    assert_includes reply.text, "Guayaquil"
    assert_includes reply.text, "27°C"
  end

  test "asks for a city when none is known" do
    reply = process("/clima")

    assert_includes reply.text, "/ciudad"
  end

  test "explains an unknown city instead of crashing" do
    reply = process("/ciudad Ciudad Inventada")

    assert_includes reply.text, "no encontré"
  end

  test "creates a reminder from a natural command" do
    process("/start")
    process("Guayaquil")

    reply = process("/recordar 07:00 L-V Tomar agua")
    reminder = Reminder.last

    assert_equal "Tomar agua", reminder.message
    assert_equal "07:00", reminder.time_of_day
    assert_equal [1, 2, 3, 4, 5], reminder.days_of_week
    assert_equal "America/Guayaquil", reminder.timezone
    assert_not_nil reminder.next_run_at
    assert_includes reply.text, "\\##{reminder.id}"
  end

  test "shows usage when the reminder command is malformed" do
    reply = process("/recordar mañana algo")

    assert_includes reply.text, "Formato"
    assert_equal 0, Reminder.count
  end

  test "lists and deletes reminders" do
    process("/start")
    process("Guayaquil")
    process("/recordar 07:00 diario Tomar agua")
    reminder = Reminder.last

    assert_includes process("/recordatorios").text, "Tomar agua"
    assert_includes process("/borrar #{reminder.id}").text, "eliminado"
    assert_equal 0, Reminder.count
  end

  test "refuses to delete another user's reminder" do
    process("/start")
    process("Guayaquil")
    process("/recordar 07:00 diario Tomar agua")
    reminder = Reminder.last

    reply = process("/borrar #{reminder.id}", telegram_id: 9999)

    assert_includes reply.text, "No encontré"
    assert_equal 1, Reminder.count
  end

  test "creates a daily weather subscription" do
    process("/start")
    process("Guayaquil")

    process("/climadiario 06:30 L-V")
    reminder = Reminder.last

    assert reminder.weather?
    assert_equal "06:30", reminder.time_of_day
    assert_equal [1, 2, 3, 4, 5], reminder.days_of_week
  end

  test "changing the timezone resyncs existing reminders" do
    process("/start")
    process("Guayaquil")
    process("/recordar 07:00 diario Tomar agua")

    process("/zona America/Bogota")

    assert_equal "America/Bogota", Reminder.last.timezone
  end

  test "rejects an invalid timezone" do
    process("/start")
    reply = process("/zona Marte/Olympus")

    assert_includes reply.text, "no es una zona horaria válida"
  end

  test "cancels a pending wizard" do
    process("/start")
    reply = process("/cancelar")

    assert_includes reply.text, "Listo"
    assert_nil BotUser.first.conversation_state
  end

  test "ignores updates without a message" do
    assert_nil TelegramUpdateProcessor.call({ "poll" => {} }, weather: FakeWeather.new)
  end

  test "answers unknown commands" do
    assert_includes process("/bailar").text, "/ayuda"
  end

  test "pauses a reminder by command" do
    process("/start")
    process("Guayaquil")
    process("/recordar 07:00 diario Tomar agua")
    reminder = Reminder.last

    reply = process("/pausar #{reminder.id}")

    assert_not reminder.reload.active?
    assert_nil reminder.next_run_at
    assert_includes reply.text, "pausado"
  end

  test "resuming recomputes the next run" do
    process("/start")
    process("Guayaquil")
    process("/recordar 07:00 diario Tomar agua")
    reminder = Reminder.last
    process("/pausar #{reminder.id}")

    process("/reanudar #{reminder.id}")

    assert reminder.reload.active?
    assert reminder.next_run_at > Time.current
  end

  test "says when a reminder was already paused or active" do
    process("/start")
    process("Guayaquil")
    process("/recordar 07:00 diario Tomar agua")
    reminder = Reminder.last

    assert_includes process("/reanudar #{reminder.id}").text, "ya estaba activo"
    process("/pausar #{reminder.id}")
    assert_includes process("/pausar #{reminder.id}").text, "ya estaba pausado"
  end

  test "a paused reminder shows as such in the listing" do
    process("/start")
    process("Guayaquil")
    process("/recordar 07:00 diario Tomar agua")
    process("/pausar #{Reminder.last.id}")

    assert_includes process("/recordatorios").text, "pausado"
  end

  test "refuses to pause someone else's reminder" do
    process("/start")
    process("Guayaquil")
    process("/recordar 07:00 diario Tomar agua")
    reminder = Reminder.last

    process("/pausar #{reminder.id}", telegram_id: 9999)

    assert reminder.reload.active?
  end

  test "asks for an id when pausing without one" do
    process("/start")

    assert_includes process("/pausar").text, "/recordatorios"
  end
end
