Rails.application.configure do
  config.enable_reloading = false
  config.eager_load = false
  config.cache_classes = true if config.respond_to?(:cache_classes=)

  config.consider_all_requests_local = true
  config.action_controller.perform_caching = false
  config.action_dispatch.show_exceptions = :rescuable
  config.action_controller.allow_forgery_protection = false

  config.active_support.deprecation = :stderr
  config.active_record.maintain_test_schema = true
end
