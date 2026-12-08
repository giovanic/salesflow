# Execução de um passo para uma inscrição: única por (inscrição, passo), então o passo nunca sai duas vezes.
# `waiting`: ligação/tarefa criada; a cadência espera a conclusão.
class CadenceStepRun < ApplicationRecord
  STATUSES = %w[done skipped failed waiting].freeze

  acts_as_tenant :organization

  belongs_to :enrollment, class_name: "CadenceEnrollment"
  belongs_to :step, class_name: "CadenceStep"

  validates :status, inclusion: { in: STATUSES }
end
