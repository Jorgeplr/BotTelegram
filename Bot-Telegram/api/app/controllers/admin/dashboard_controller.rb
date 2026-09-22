module Admin
  class DashboardController < BaseController
    def show
      @bot_users_count = BotUser.count
      @active_reminders_count = Reminder.active.count
      @pending_count = Delivery.pending.count
      @failed_today = Delivery.where(status: "failed", created_at: 24.hours.ago..).count
      @next_runs = Reminder.active.where.not(next_run_at: nil).order(:next_run_at).limit(10).includes(:bot_user)
      @recent_deliveries = Delivery.recent.limit(10).includes(:bot_user)
    end
  end
end
