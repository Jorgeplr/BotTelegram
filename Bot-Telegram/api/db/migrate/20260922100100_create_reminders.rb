class CreateReminders < ActiveRecord::Migration[8.0]
  def change
    create_table :reminders do |t|
      t.references :bot_user, null: false, foreign_key: true
      t.string :kind, null: false, default: "text"
      t.string :title
      t.text :message
      t.string :time_of_day, null: false
      t.integer :days_of_week, null: false, array: true, default: []
      # Sin default: un recordatorio siempre hereda la zona de su usuario.
      t.string :timezone, null: false
      t.boolean :active, null: false, default: true
      t.datetime :next_run_at
      t.datetime :last_run_at

      t.timestamps
    end

    add_index :reminders, %i[active next_run_at]
  end
end
