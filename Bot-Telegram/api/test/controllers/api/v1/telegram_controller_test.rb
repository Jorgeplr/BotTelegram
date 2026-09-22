require "test_helper"

class Api::V1::TelegramControllerTest < ActionDispatch::IntegrationTest
  setup do
    @headers = { "X-Api-Key" => ENV.fetch("INTERNAL_API_KEY"), "Content-Type" => "application/json" }
  end

  test "requires the api key" do
    post "/api/v1/telegram/updates", params: {}.to_json, headers: { "Content-Type" => "application/json" }

    assert_response :unauthorized
  end

  test "returns a reply for a known command" do
    payload = {
      message: {
        chat: { id: 555 },
        from: { id: 555, first_name: "Jorge" },
        text: "/ayuda"
      }
    }

    post "/api/v1/telegram/updates", params: payload.to_json, headers: @headers
    body = response.parsed_body

    assert_response :success
    assert_equal true, body["reply"]
    assert_equal 555, body["chat_id"]
    assert_includes body["text"], "/clima"
  end

  test "stays quiet for updates with no message" do
    post "/api/v1/telegram/updates", params: { poll_answer: {} }.to_json, headers: @headers

    assert_response :success
    assert_equal false, response.parsed_body["reply"]
  end
end
