class CreateCrewMemberships < ActiveRecord::Migration[8.1]
  def change
    create_enum :crew_membership_role, %w[member moderator captain]

    create_table :crew_memberships, id: :uuid, default: -> { "gen_random_uuid()" } do |t|
      t.references :crew, type: :uuid, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :user, type: :uuid, null: false, foreign_key: { on_delete: :cascade }
      t.enum :role, enum_type: :crew_membership_role, default: "member", null: false
      t.datetime :joined_at, null: false, default: -> { "CURRENT_TIMESTAMP" }
      t.timestamps

      t.index %i[crew_id user_id], unique: true
      t.index :crew_id, unique: true, where: "role = 'captain'", name: "index_crew_memberships_on_captain"
    end
  end
end
