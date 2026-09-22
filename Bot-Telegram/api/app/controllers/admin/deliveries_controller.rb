module Admin
  class DeliveriesController < BaseController
    def index
      @status = params[:status].presence_in(Delivery::STATUSES)
      scope = Delivery.includes(:bot_user, :reminder).recent
      scope = scope.where(status: @status) if @status

      @deliveries = scope.limit(200)
    end
  end
end
