class Reminder < ApplicationRecord
  include TimezoneValidatable

  KINDS = %w[text weather].freeze
  ALL_DAYS = (0..6).to_a.freeze

  belongs_to :bot_user
  has_many :deliveries, dependent: :destroy

  validates :kind, inclusion: { in: KINDS }
  validates :time_of_day, format: { with: /\A([01]\d|2[0-3]):[0-5]\d\z/, message: "debe tener formato HH:MM" }
  validates :timezone, presence: true
  validates_timezone :timezone
  validate :days_of_week_must_be_valid
  validate :text_reminders_need_a_message

  before_validation :default_timezone_from_user
  before_save :refresh_next_run_at, if: :schedule_changed?

  scope :active, -> { where(active: true) }
  scope :due, ->(now = Time.current) { active.where(next_run_at: ..now) }

  def schedule_changed?
    new_record? || time_of_day_changed? || days_of_week_changed? ||
      timezone_changed? || active_changed? || next_run_at.nil?
  end

  def refresh_next_run_at(from: Time.current)
    self.next_run_at =
      if active? && days_of_week.present?
        NextRunCalculator.call(
          time_of_day: time_of_day,
          days_of_week: days_of_week,
          timezone: timezone,
          from: from
        )
      end
  end

  def weather?
    kind == "weather"
  end

  def human_days
    return "todos los días" if days_of_week.sort == ALL_DAYS
    days_of_week.sort.map { |d| DayTokenParser::LABELS.fetch(d) }.join(", ")
  end

  # Consecutive most-recent deliveries the user ticked off. Bounded so a long
  # running reminder does not load its whole history.
  def current_streak
    deliveries.order(scheduled_for: :desc)
      .limit(Delivery::STREAK_WINDOW)
      .take_while { |delivery| delivery.acknowledged_at.present? }
      .size
  end

  def summary
    "##{id} · #{time_of_day} · #{human_days} · #{weather? ? 'clima' : title.presence || message.to_s.truncate(40)}"
  end

  private

  def default_timezone_from_user
    self.timezone = bot_user.timezone if timezone.blank? && bot_user
  end

  def days_of_week_must_be_valid
    if days_of_week.blank?
      errors.add(:days_of_week, "debe incluir al menos un día")
    elsif days_of_week.any? { |d| !ALL_DAYS.include?(d) }
      errors.add(:days_of_week, "sólo acepta valores entre 0 (domingo) y 6 (sábado)")
    elsif days_of_week.uniq.length != days_of_week.length
      errors.add(:days_of_week, "no puede repetir días")
    end
  end

  def text_reminders_need_a_message
    errors.add(:message, "no puede estar vacío") if kind == "text" && message.blank?
  end
end
