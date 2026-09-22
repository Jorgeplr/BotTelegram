class ConversationState < ApplicationRecord
  TTL = 10.minutes

  belongs_to :bot_user

  validates :step, presence: true

  def expired?
    expires_at.present? && expires_at < Time.current
  end

  def self.start!(bot_user, step, data = {})
    state = find_or_initialize_by(bot_user: bot_user)
    state.update!(step: step, data: data, expires_at: TTL.from_now)
    state
  end
end
