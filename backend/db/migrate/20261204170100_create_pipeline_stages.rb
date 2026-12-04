class CreatePipelineStages < ActiveRecord::Migration[8.1]
  # Cópia fixa das etapas padrão (migrations não dependem de constantes da aplicação).
  DEFAULT_STAGES = [
    [ "Novo", "open", "slate" ], [ "Atribuído", "open", "sky" ], [ "Em contato", "open", "indigo" ],
    [ "Qualificado", "open", "violet" ], [ "Reunião agendada", "open", "amber" ],
    [ "Oportunidade", "won", "emerald" ], [ "Desqualificado", "lost", "rose" ]
  ].freeze

  def up
    create_table :pipeline_stages, id: :uuid do |t|
      t.references :organization, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :name, null: false
      t.string :kind, null: false, default: "open"
      t.string :color, null: false, default: "slate"
      t.integer :position, null: false
      t.timestamps
    end
    add_index :pipeline_stages, %i[organization_id id], unique: true
    add_index :pipeline_stages, %i[organization_id position]
    add_index :pipeline_stages, "organization_id, lower(name)", unique: true, name: "index_pipeline_stages_on_org_and_name"
    add_check_constraint :pipeline_stages, "kind IN ('open', 'won', 'lost')", name: "pipeline_stages_kind_check"

    # Organizações já existentes ganham o pipeline padrão.
    values = DEFAULT_STAGES.each_with_index.map do |(name, kind, color), position|
      "(#{quote(name)}, #{quote(kind)}, #{quote(color)}, #{position})"
    end.join(", ")
    execute <<~SQL.squish
      INSERT INTO pipeline_stages (organization_id, name, kind, color, position, created_at, updated_at)
      SELECT organizations.id, stages.name, stages.kind, stages.color, stages.position, NOW(), NOW()
      FROM organizations CROSS JOIN (VALUES #{values}) AS stages(name, kind, color, position)
    SQL
  end

  def down
    drop_table :pipeline_stages
  end

  private

  def quote(value) = connection.quote(value)
end
