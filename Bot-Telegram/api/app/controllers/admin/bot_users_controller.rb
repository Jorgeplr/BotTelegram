module Admin
  class BotUsersController < BaseController
    before_action :set_bot_user, only: %i[show edit update destroy]

    def index
      @bot_users = BotUser.order(created_at: :desc)
    end

    def show
      @reminders = @bot_user.reminders.order(:id)
      @deliveries = @bot_user.deliveries.recent.limit(25)
    end

    def edit; end

    def update
      if @bot_user.update(bot_user_params)
        @bot_user.reminders.find_each { |r| r.update(timezone: @bot_user.timezone) }
        redirect_to admin_bot_user_path(@bot_user), notice: "Usuario actualizado."
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      @bot_user.destroy
      redirect_to admin_bot_users_path, notice: "Usuario eliminado."
    end

    private

    def set_bot_user
      @bot_user = BotUser.find(params[:id])
    end

    def bot_user_params
      params.require(:bot_user).permit(:city, :latitude, :longitude, :timezone, :active)
    end
  end
end
