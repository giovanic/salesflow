# GET /<recurso>/:id/history — linha do tempo de alterações de um registro do CRM.
module RecordHistory
  extend ActiveSupport::Concern

  def history
    record = find_record
    authorize record, :history?
    records, meta = paginate(record.history_events.includes(:actor).recent)
    render_data(HistoryEventSerializer.many(records), meta: meta)
  end
end
