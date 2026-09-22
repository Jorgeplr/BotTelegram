class BotUser < ApplicationRecord
  include TimezoneValidatable

  has_many :reminders, dependent: :destroy
  has_many :deliveries, dependent: :destroy
  has_one :conversation_state, dependent: :destroy

  validates :telegram_id, presence: true, uniqueness: true
  validates :chat_id, presence: true
  validates :timezone, presence: true
  validates_timezone :timezone

  scope :active, -> { where(active: true) }

  def display_name
    first_name.presence || username.presence || "Usuario #{telegram_id}"
  end

  def located?
    latitude.present? && longitude.present?
  end

  def time_zone
    ActiveSupport::TimeZone[timezone] || ActiveSupport::TimeZone["UTC"]
  end
end
