# Catálogo fixo dos indicadores que podem ter meta (como o catálogo de permissões).
# `owner`: de quem é o número — o autor da atividade, quem agendou a reunião, o executivo
# responsável por ela ou o dono do lead no momento da conversão.
module Analytics
  METRICS = {
    "activities" => { label: "Atividades registradas", owner: :user },
    "calls" => { label: "Ligações", owner: :user },
    "meetings_booked" => { label: "Reuniões agendadas", owner: :booked_by },
    "meetings_held" => { label: "Reuniões realizadas", owner: :booked_by },
    "leads_converted" => { label: "Leads convertidos", owner: :lead_owner },
    "meetings_received" => { label: "Reuniões recebidas (executivo)", owner: :assigned_to },
    "meetings_attended" => { label: "Reuniões realizadas como executivo", owner: :assigned_to }
  }.freeze

  METRIC_KEYS = METRICS.keys.freeze

  def self.metrics_for_api = METRICS.map { |key, metric| { key: key, label: metric[:label] } }
end
