# Paginação por página/tamanho. Resposta: meta.pagination { page, per_page, total, total_pages }.
module Pagination
  DEFAULT_PER_PAGE = 25
  MAX_PER_PAGE = 100

  private

  def paginate(scope)
    page = [ params[:page].to_i, 1 ].max
    per_page = params[:per_page].to_i
    per_page = DEFAULT_PER_PAGE unless per_page.between?(1, MAX_PER_PAGE)
    total = scope.count
    records = scope.offset((page - 1) * per_page).limit(per_page)
    meta = { pagination: { page: page, per_page: per_page, total: total, total_pages: (total.to_f / per_page).ceil } }
    [ records, meta ]
  end
end
