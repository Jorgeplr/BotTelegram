class CreateConversationStates < ActiveRecord::Migration[8.0]
  def change
    create_table :conversation_states do |t|
      t.references :bot_user, null: false, foreign_key: true, index: { unique: true }
      t.string :step, null: false
      t.jsonb :data, null: false, default: {}
      t.datetime :expires_at

      t.timestamps
    end
  end
end
