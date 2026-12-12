# Isolamento por organização no banco (lib/row_level_security.rb). As próximas migrations não precisam repetir: a
# instalação roda depois de todo `db:migrate`.
class EnableRowLevelSecurity < ActiveRecord::Migration[8.1]
  def up = RowLevelSecurity.install!(connection)
  def down = RowLevelSecurity.uninstall!(connection)
end
