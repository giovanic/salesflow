# `record` é o Hash de Ai::Usage.
class AiUsageSerializer < ApplicationSerializer
  def as_json = record
end
