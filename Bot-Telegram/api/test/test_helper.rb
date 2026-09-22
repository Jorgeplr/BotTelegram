ENV["RAILS_ENV"] = "test"
ENV["INTERNAL_API_KEY"] ||= "test-key"

require_relative "../config/environment"
require "rails/test_help"
require "webmock/minitest"

module ActiveSupport
  class TestCase
    parallelize(workers: 1)

    def build_bot_user(**attrs)
      BotUser.create!({
        telegram_id: rand(1_000_000..9_999_999),
        chat_id: rand(1_000_000..9_999_999),
        first_name: "Jorge",
        city: "Guayaquil, Ecuador",
        latitude: -2.19,
        longitude: -79.88,
        timezone: "America/Guayaquil"
      }.merge(attrs))
    end
  end
end
