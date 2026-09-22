module TimezoneValidatable
  extend ActiveSupport::Concern

  class_methods do
    def validates_timezone(attribute)
      validate do
        value = public_send(attribute)
        errors.add(attribute, "no es una zona horaria IANA válida") if value.present? && ActiveSupport::TimeZone[value].nil?
      end
    end
  end
end
