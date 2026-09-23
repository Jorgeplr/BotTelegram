# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.0].define(version: 2026_09_22_100500) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "admin_users", force: :cascade do |t|
    t.string "email", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_admin_users_on_email", unique: true
  end

  create_table "bot_users", force: :cascade do |t|
    t.bigint "telegram_id", null: false
    t.bigint "chat_id", null: false
    t.string "username"
    t.string "first_name"
    t.string "city"
    t.decimal "latitude", precision: 9, scale: 6
    t.decimal "longitude", precision: 9, scale: 6
    t.string "timezone", default: "UTC", null: false
    t.string "locale", default: "es", null: false
    t.boolean "active", default: true, null: false
    t.datetime "last_seen_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["telegram_id"], name: "index_bot_users_on_telegram_id", unique: true
  end

  create_table "conversation_states", force: :cascade do |t|
    t.bigint "bot_user_id", null: false
    t.string "step", null: false
    t.jsonb "data", default: {}, null: false
    t.datetime "expires_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["bot_user_id"], name: "index_conversation_states_on_bot_user_id", unique: true
  end

  create_table "deliveries", force: :cascade do |t|
    t.bigint "reminder_id", null: false
    t.bigint "bot_user_id", null: false
    t.string "status", default: "pending", null: false
    t.text "body", null: false
    t.datetime "scheduled_for", null: false
    t.datetime "sent_at"
    t.text "error"
    t.integer "attempts", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "acknowledged_at"
    t.index ["bot_user_id"], name: "index_deliveries_on_bot_user_id"
    t.index ["reminder_id", "scheduled_for"], name: "index_deliveries_on_reminder_id_and_scheduled_for", unique: true
    t.index ["reminder_id"], name: "index_deliveries_on_reminder_id"
    t.index ["status", "scheduled_for"], name: "index_deliveries_on_status_and_scheduled_for"
  end

  create_table "reminders", force: :cascade do |t|
    t.bigint "bot_user_id", null: false
    t.string "kind", default: "text", null: false
    t.string "title"
    t.text "message"
    t.string "time_of_day", null: false
    t.integer "days_of_week", default: [], null: false, array: true
    t.string "timezone", null: false
    t.boolean "active", default: true, null: false
    t.datetime "next_run_at"
    t.datetime "last_run_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active", "next_run_at"], name: "index_reminders_on_active_and_next_run_at"
    t.index ["bot_user_id"], name: "index_reminders_on_bot_user_id"
  end

  add_foreign_key "conversation_states", "bot_users"
  add_foreign_key "deliveries", "bot_users"
  add_foreign_key "deliveries", "reminders"
  add_foreign_key "reminders", "bot_users"
end
