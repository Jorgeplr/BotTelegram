module Api
  module V1
    class TelegramController < BaseController
      # n8n forwards the raw Telegram update. The response is what n8n should
      # send back to the chat; a null reply means "stay quiet".
      def update
        reply = TelegramUpdateProcessor.call(update_payload)

        if reply.nil?
          render json: { reply: false }
        else
          render json: reply.to_h.merge(reply: true)
        end
      end

      private

      def update_payload
        params.permit!.to_h.except("controller", "action", "telegram")
      end
    end
  end
end
