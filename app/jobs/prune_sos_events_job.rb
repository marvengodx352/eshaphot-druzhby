class PruneSosEventsJob < ApplicationJob
  queue_as :default

  def perform
    SosEvent.expired.find_each(batch_size: 500) do |event|
      event.destroy!
    rescue ActiveRecord::RecordNotFound
      raise if SosEvent.exists?(event.id)
    end
  end
end
