require "test_helper"

class Admin::PanelTest < ActionDispatch::IntegrationTest
  setup do
    @admin = AdminUser.create!(email: "admin@bot.local", password: "supersecreta")
  end

  def sign_in
    post admin_session_path, params: { email: @admin.email, password: "supersecreta" }
  end

  test "renders the login page to anonymous visitors" do
    get new_admin_session_path

    assert_response :success
    assert_includes response.body, "Iniciar sesión"
  end

  test "sends anonymous visitors to the login page" do
    get admin_root_path

    assert_redirected_to new_admin_session_path
  end

  test "rejects wrong credentials" do
    post admin_session_path, params: { email: @admin.email, password: "incorrecta" }

    assert_response :unprocessable_entity
    assert_includes response.body, "incorrectos"
  end

  test "signs in and renders the dashboard" do
    sign_in
    assert_redirected_to admin_root_path

    get admin_root_path
    assert_response :success
  end

  test "renders every admin section" do
    bot_user = build_bot_user
    reminder = bot_user.reminders.create!(
      kind: "text", message: "Tomar agua", time_of_day: "07:00", days_of_week: [1, 3, 5]
    )
    Delivery.create!(
      reminder: reminder, bot_user: bot_user, status: "sent",
      body: "Tomar agua", scheduled_for: 1.hour.ago, sent_at: 1.hour.ago
    )
    sign_in

    [
      admin_root_path,
      admin_bot_users_path,
      admin_bot_user_path(bot_user),
      edit_admin_bot_user_path(bot_user),
      admin_reminders_path,
      new_admin_reminder_path,
      edit_admin_reminder_path(reminder),
      admin_deliveries_path,
      admin_deliveries_path(status: "sent")
    ].each do |path|
      get path
      assert_response :success, "#{path} respondió #{response.status}"
    end
  end

  test "creates a reminder from the panel" do
    bot_user = build_bot_user
    sign_in

    post admin_reminders_path, params: {
      reminder: {
        bot_user_id: bot_user.id, kind: "text", message: "Estirar",
        time_of_day: "21:30", days_of_week: ["", "1", "5"],
        timezone: "America/Guayaquil", active: "1"
      }
    }

    assert_redirected_to admin_reminders_path
    assert_equal [1, 5], Reminder.last.days_of_week
  end

  test "signs out" do
    sign_in
    delete admin_session_path

    get admin_root_path
    assert_redirected_to new_admin_session_path
  end
end
