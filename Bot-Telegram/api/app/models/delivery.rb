class Delivery < ApplicationRecord
  STATUSES = %w[pending sent failed].freeze

  belongs_to :reminder
  belongs_to :bot_user

  validates :status, inclusion: { in: STATUSES }
  validates :body, presence: true

  scope :pending, -> { where(status: "pending") }
  scope :recent, -> { order(created_at: :desc) }

  def mark_sent!
    update!(status: "sent", sent_at: Time.current, attempts: attempts + 1, error: nil)
  end

  def mark_failed!(message)
    update!(status: "failed", attempts: attempts + 1, error: message.to_s.truncate(1000))
  end
end
