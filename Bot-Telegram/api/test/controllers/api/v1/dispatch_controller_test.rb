require "test_helper"

class Api::V1::DispatchControllerTest < ActionDispatch::IntegrationTest
  setup do
    @bot_user = build_bot_user
    @headers = { "X-Api-Key" => ENV.fetch("INTERNAL_API_KEY") }
  end

  def due_reminder
    reminder = @bot_user.reminders.create!(
      kind: "text", message: "Tomar agua", time_of_day: "07:00", days_of_week: (0..6).to_a
    )
    reminder.update_columns(next_run_at: 1.minute.ago)
    reminder
  end

  test "rejects requests without the api key" do
    get "/api/v1/dispatch/due"

    assert_response :unauthorized
  end

  test "rejects a wrong api key" do
    get "/api/v1/dispatch/due", headers: { "X-Api-Key" => "nope" }

    assert_response :unauthorized
  end

  test "returns due deliveries shaped for the Telegram node" do
    due_reminder

    get "/api/v1/dispatch/due", headers: @headers
    body = response.parsed_body

    assert_response :success
    assert_equal 1, body["count"]
    assert_equal @bot_user.chat_id, body["deliveries"].first["chat_id"]
    assert_equal "Tomar agua", body["deliveries"].first["text"]
  end

  test "marks a delivery as sent" do
    due_reminder
    get "/api/v1/dispatch/due", headers: @headers
    id = response.parsed_body["deliveries"].first["delivery_id"]

    post "/api/v1/dispatch/#{id}/sent", headers: @headers

    assert_response :success
    assert_equal "sent", Delivery.find(id).status
  end

  test "records a failure with its reason" do
    due_reminder
    get "/api/v1/dispatch/due", headers: @headers
    id = response.parsed_body["deliveries"].first["delivery_id"]

    post "/api/v1/dispatch/#{id}/failed", params: { error: "chat not found" }, headers: @headers

    delivery = Delivery.find(id)
    assert_equal "failed", delivery.status
    assert_equal "chat not found", delivery.error
  end

  test "returns 404 for an unknown delivery" do
    post "/api/v1/dispatch/999999/sent", headers: @headers

    assert_response :not_found
  end
end
