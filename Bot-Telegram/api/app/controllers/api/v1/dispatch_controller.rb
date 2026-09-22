module Api
  module V1
    class DispatchController < BaseController
      # Polled by n8n once a minute.
      def due
        deliveries = DispatchService.new.collect

        render json: {
          count: deliveries.size,
          deliveries: deliveries.map { |delivery| serialize(delivery) }
        }
      end

      def sent
        delivery = Delivery.find(params[:id])
        delivery.mark_sent!

        render json: { id: delivery.id, status: delivery.status }
      end

      def failed
        delivery = Delivery.find(params[:id])
        delivery.mark_failed!(params[:error])

        render json: { id: delivery.id, status: delivery.status }
      end

      private

      def serialize(delivery)
        {
          delivery_id: delivery.id,
          chat_id: delivery.bot_user.chat_id,
          text: delivery.body,
          parse_mode: "MarkdownV2",
          scheduled_for: delivery.scheduled_for.iso8601
        }
      end
    end
  end
end
