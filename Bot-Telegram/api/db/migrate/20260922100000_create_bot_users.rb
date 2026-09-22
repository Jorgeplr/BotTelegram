class CreateBotUsers < ActiveRecord::Migration[8.0]
  def change
    create_table :bot_users do |t|
      t.bigint :telegram_id, null: false
      t.bigint :chat_id, null: false
      t.string :username
      t.string :first_name
      t.string :city
      t.decimal :latitude, precision: 9, scale: 6
      t.decimal :longitude, precision: 9, scale: 6
      t.string :timezone, null: false, default: "UTC"
      t.string :locale, null: false, default: "es"
      t.boolean :active, null: false, default: true
      t.datetime :last_seen_at

      t.timestamps
    end

    add_index :bot_users, :telegram_id, unique: true
  end
end
