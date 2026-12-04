# Busca por trecho (ILIKE '%termo%') em nomes e e-mails com índice GIN de trigramas.
class EnablePgTrgm < ActiveRecord::Migration[8.1]
  def change
    enable_extension "pg_trgm"
  end
end
