class ShameMapEntry < ApplicationRecord
  COORDINATE_STEP = BigDecimal("0.002")

  belongs_to :crew
  belongs_to :sos_event

  validates :lat, numericality: { in: -90..90 }
  validates :lng, numericality: { in: -180..180 }
  validates :caption, length: { maximum: 160 }
  validate :coordinates_on_grid
  validate :event_in_crew

  private

  def coordinates_on_grid
    %i[lat lng].each do |attribute|
      value = public_send(attribute)
      next unless value&.finite?

      errors.add(attribute, :invalid) unless (value % COORDINATE_STEP).zero?
    end
  end

  def event_in_crew
    errors.add(:sos_event, :invalid) if sos_event && sos_event.crew_id != crew_id
  end
end
