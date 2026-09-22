Rails.application.configure do
  config.enable_reloading = false
  config.eager_load = true
  config.consider_all_requests_local = false
  config.action_controller.perform_caching = true

  # TLS is terminated by Traefik in front of the container.
  config.force_ssl = false
  # Dokploy/Traefik terminan TLS; en local sin dominio se pone ASSUME_SSL=false.
  config.assume_ssl = ENV.fetch("ASSUME_SSL", "true") == "true"

  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")
  config.logger = ActiveSupport::Logger.new($stdout)
    .tap { |logger| logger.formatter = ::Logger::Formatter.new }
    .then { |logger| ActiveSupport::TaggedLogging.new(logger) }
  config.log_tags = [:request_id]

  config.active_support.report_deprecations = false
  config.active_record.dump_schema_after_migration = false

  config.action_dispatch.show_exceptions = :all
end
