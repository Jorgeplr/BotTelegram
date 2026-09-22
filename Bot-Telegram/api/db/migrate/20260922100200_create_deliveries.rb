class CreateDeliveries < ActiveRecord::Migration[8.0]
  def change
    create_table :deliveries do |t|
      t.references :reminder, null: false, foreign_key: true
      t.references :bot_user, null: false, foreign_key: true
      t.string :status, null: false, default: "pending"
      t.text :body, null: false
      t.datetime :scheduled_for, null: false
      t.datetime :sent_at
      t.text :error
      t.integer :attempts, null: false, default: 0

      t.timestamps
    end

    add_index :deliveries, %i[status scheduled_for]
    add_index :deliveries, %i[reminder_id scheduled_for], unique: true
  end
end
