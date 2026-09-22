class AddAcknowledgementToDeliveries < ActiveRecord::Migration[8.0]
  def change
    add_column :deliveries, :acknowledged_at, :datetime
  end
end
