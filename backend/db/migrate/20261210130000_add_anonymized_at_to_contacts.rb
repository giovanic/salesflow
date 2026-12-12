# Titular anonimizado (LGPD art. 18, VI): o registro fica, sem a pessoa. Os endereços continuam bloqueados pelo
# resumo em `suppressions`.
class AddAnonymizedAtToContacts < ActiveRecord::Migration[8.1]
  STOP_REASONS = %w[replied meeting_booked lead_closed opted_out bounced manual campaign_finished contact_missing].freeze

  def up
    add_column :contacts, :anonymized_at, :datetime
    replace_stop_reasons(STOP_REASONS + %w[privacy])
  end

  def down
    execute "UPDATE cadence_enrollments SET stop_reason = 'manual' WHERE stop_reason = 'privacy'"
    replace_stop_reasons(STOP_REASONS)
    remove_column :contacts, :anonymized_at
  end

  private

  def replace_stop_reasons(reasons)
    remove_check_constraint :cadence_enrollments, name: "cadence_enrollments_stop_reason_check"
    add_check_constraint :cadence_enrollments,
      "stop_reason IS NULL OR stop_reason IN (#{reasons.map { |reason| "'#{reason}'" }.join(', ')})",
      name: "cadence_enrollments_stop_reason_check"
  end
end
