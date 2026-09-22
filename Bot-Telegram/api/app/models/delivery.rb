class Delivery < ApplicationRecord
  STATUSES = %w[pending sent failed].freeze
  STREAK_WINDOW = 60
  DEFAULT_SNOOZE_MINUTES = 10

  belongs_to :reminder
  belongs_to :bot_user

  validates :status, inclusion: { in: STATUSES }
  validates :body, presence: true

  scope :pending, -> { where(status: "pending") }
  # Snoozed deliveries are pending but scheduled ahead, so the dispatcher must
  # filter by time rather than handing out everything that is pending.
  scope :ready, ->(now = Time.current) { pending.where(scheduled_for: ..now) }
  scope :recent, -> { order(created_at: :desc) }

  def mark_sent!
    update!(status: "sent", sent_at: Time.current, attempts: attempts + 1, error: nil)
  end

  def mark_failed!(message)
    update!(status: "failed", attempts: attempts + 1, error: message.to_s.truncate(1000))
  end

  def acknowledge!
    update!(acknowledged_at: Time.current) if acknowledged_at.nil?
    self
  end

  def snooze!(minutes)
    at = minutes.to_i.minutes.from_now

    reminder.deliveries.create!(
      bot_user: bot_user,
      status: "pending",
      body: body,
      scheduled_for: at
    )

    at
  end
end
