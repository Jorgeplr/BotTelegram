module Api
  module V1
    class BaseController < ActionController::API
      before_action :authenticate!

      rescue_from ActiveRecord::RecordNotFound do
        render json: { error: "not_found" }, status: :not_found
      end

      private

      def authenticate!
        expected = ENV["INTERNAL_API_KEY"].to_s
        provided = request.headers["X-Api-Key"].to_s

        if expected.empty?
          Rails.logger.error("[auth] INTERNAL_API_KEY is not set; refusing every request")
          return render(json: { error: "server_misconfigured" }, status: :service_unavailable)
        end

        return if ActiveSupport::SecurityUtils.secure_compare(expected, provided)

        render json: { error: "unauthorized" }, status: :unauthorized
      end
    end
  end
end
