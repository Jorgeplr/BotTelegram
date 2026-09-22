module Admin
  class RemindersController < BaseController
    before_action :set_reminder, only: %i[edit update destroy]

    def index
      @reminders = Reminder.includes(:bot_user).order(:next_run_at)
    end

    def new
      @reminder = Reminder.new(kind: "text", time_of_day: "08:00", days_of_week: (1..5).to_a)
    end

    def create
      @reminder = Reminder.new(reminder_params)

      if @reminder.save
        redirect_to admin_reminders_path, notice: "Recordatorio creado."
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit; end

    def update
      if @reminder.update(reminder_params)
        redirect_to admin_reminders_path, notice: "Recordatorio actualizado."
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      @reminder.destroy
      redirect_to admin_reminders_path, notice: "Recordatorio eliminado."
    end

    private

    def set_reminder
      @reminder = Reminder.find(params[:id])
    end

    def reminder_params
      permitted = params.require(:reminder)
        .permit(:bot_user_id, :kind, :title, :message, :time_of_day, :timezone, :active, days_of_week: [])

      permitted[:days_of_week] = Array(permitted[:days_of_week]).reject(&:blank?).map(&:to_i)
      permitted
    end
  end
end
