class CreateTags < ActiveRecord::Migration[8.1]
  def change
    create_table :tags, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :name, null: false
      t.string :color, null: false, default: "slate"
      t.timestamps
    end
    add_index :tags, %i[organization_id id], unique: true
    add_index :tags, "organization_id, lower(name)", unique: true, name: "index_tags_on_org_and_name"

    create_table :taggings, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.uuid :tag_id, null: false
      t.string :taggable_type, null: false
      t.uuid :taggable_id, null: false
      t.datetime :created_at, null: false
    end
    add_index :taggings, %i[tag_id taggable_type taggable_id], unique: true
    add_index :taggings, %i[organization_id taggable_type taggable_id]
    add_foreign_key :taggings, :tags, column: %i[organization_id tag_id], primary_key: %i[organization_id id],
      on_delete: :cascade
  end
end
