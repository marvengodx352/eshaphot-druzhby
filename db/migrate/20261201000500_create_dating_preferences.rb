class CreateDatingPreferences < ActiveRecord::Migration[8.1]
  def change
    create_enum :dating_gender_preference, %w[any women men non_binary_only prefer_not_to_say]

    create_table :dating_preferences, id: :uuid, default: -> { "gen_random_uuid()" } do |t|
      t.references :user, type: :uuid, null: false, index: { unique: true }, foreign_key: { on_delete: :cascade }
      t.enum :gender_preference, enum_type: :dating_gender_preference, default: "prefer_not_to_say", null: false
      t.boolean :visible_to_crew, default: false, null: false
      t.timestamps
    end
  end
end
