require_relative "boot"

require "rails"
require "active_model/railtie"
require "active_record/railtie"
require "action_controller/railtie"
require "action_view/railtie"
require "rails/test_unit/railtie"

Bundler.require(*Rails.groups)

module BotTelegram
  class Application < Rails::Application
    config.load_defaults 8.0

    config.autoload_lib(ignore: %w[tasks])

    # Everything is stored in UTC. Per-user local time is resolved by
    # NextRunCalculator using the timezone saved on each BotUser.
    config.time_zone = "UTC"
    config.active_record.default_timezone = :utc

    config.i18n.default_locale = :es
    config.i18n.available_locales = %i[es en]

    config.generators do |g|
      g.system_tests = nil
      g.helper false
    end
  end
end
