# Isolamento por organização dentro do PostgreSQL (ADR-004), abaixo do acts_as_tenant: mesmo um SQL escrito à mão sem
# `organization_id` só enxerga e só grava linhas da organização ativa.
#
# - Toda tabela com `organization_id` tem a política `tenant_isolation`, instalada depois de `db:migrate` e de
#   `db:schema:load` (o schema.rb não guarda políticas).
# - A política só vale para quem não é dono das tabelas nem superusuário. Em execução, a aplicação troca para o papel
#   ROLE (`DATABASE_ROLE` no database.yml); migrations e seeds rodam com o dono.
# - A organização ativa do ActsAsTenant vai para a sessão do banco antes da consulta, só quando muda
#   (ConnectionContext). `ActsAsTenant.without_tenant` libera todas, de propósito e à vista no código.
module RowLevelSecurity
  ROLE = "salesflow_app".freeze
  POLICY = "tenant_isolation".freeze
  SETTING = "app.organization_id".freeze
  BYPASS = "app.all_organizations".freeze
  CONDITION = "organization_id = NULLIF(current_setting('#{SETTING}', true), '')::uuid " \
    "OR current_setting('#{BYPASS}', true) = 'on'".freeze

  module_function

  def install!(connection = ActiveRecord::Base.connection)
    connection.execute(<<~SQL)
      DO $$ BEGIN
        IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = '#{ROLE}') THEN
          CREATE ROLE #{ROLE} NOLOGIN;
        END IF;
        IF NOT pg_has_role(current_user, '#{ROLE}', 'MEMBER') THEN
          GRANT #{ROLE} TO CURRENT_USER;
        END IF;
      END $$;
      GRANT USAGE ON SCHEMA public TO #{ROLE};
      GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO #{ROLE};
      GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO #{ROLE};
    SQL
    # Só as tabelas que ainda não têm: o ALTER TABLE trava a tabela, e isto roda a cada implantação, com o app no ar.
    (tenant_tables(connection) - protected_tables(connection)).each do |table|
      name = connection.quote_table_name(table)
      connection.execute(<<~SQL)
        ALTER TABLE #{name} ENABLE ROW LEVEL SECURITY;
        DROP POLICY IF EXISTS #{POLICY} ON #{name};
        CREATE POLICY #{POLICY} ON #{name} USING (#{CONDITION}) WITH CHECK (#{CONDITION});
      SQL
    end
  end

  # A conexão atual está sujeita à política? (falso para dono das tabelas e superusuário)
  def active?(connection = ActiveRecord::Base.connection) = connection.select_value("SELECT row_security_active('memberships')")

  def protected_tables(connection = ActiveRecord::Base.connection)
    connection.select_values(<<~SQL)
      SELECT c.relname FROM pg_policy p JOIN pg_class c ON c.oid = p.polrelid
      WHERE p.polname = '#{POLICY}' AND c.relrowsecurity AND c.relnamespace = 'public'::regnamespace
    SQL
  end

  def uninstall!(connection = ActiveRecord::Base.connection)
    tenant_tables(connection).each do |table|
      name = connection.quote_table_name(table)
      connection.execute("DROP POLICY IF EXISTS #{POLICY} ON #{name}; ALTER TABLE #{name} DISABLE ROW LEVEL SECURITY;")
    end
  end

  def tenant_tables(connection = ActiveRecord::Base.connection)
    connection.select_values(<<~SQL)
      SELECT c.table_name FROM information_schema.columns c
      JOIN information_schema.tables t ON t.table_schema = c.table_schema AND t.table_name = c.table_name
      WHERE c.table_schema = 'public' AND c.column_name = 'organization_id' AND t.table_type = 'BASE TABLE'
      ORDER BY c.table_name
    SQL
  end

  # Reinstala depois de migrar ou de carregar o schema: tabela nova nunca fica sem política.
  module DatabaseTasks
    def migrate(...) = super.tap { RowLevelSecurity.install!(migration_connection) }
    def load_schema(...) = super.tap { RowLevelSecurity.install!(migration_connection) }
  end

  # Põe a organização ativa na sessão do banco antes da consulta, pela mesma conexão.
  module ConnectionContext
    private

    def perform_query(raw_connection, sql, ...)
      sync_tenant(raw_connection)
      super
    ensure
      # O valor definido dentro de uma transação desfeita volta ao de antes dela.
      @tenant_context = nil if sql.start_with?("ROLLBACK")
    end

    def configure_connection
      @tenant_context = nil
      super
    end

    # [organização, "on" quando enxerga todas]
    def desired_tenant_context
      ActsAsTenant.unscoped? ? [ "", "on" ] : [ ActsAsTenant.current_tenant&.id.to_s, "off" ]
    end

    def sync_tenant(raw_connection)
      context = desired_tenant_context
      # Transação já perdida: só falta o ROLLBACK, e o banco recusaria o comando.
      return if context == @tenant_context || raw_connection.transaction_status == PG::PQTRANS_INERROR

      raw_connection.exec_params("SELECT set_config('#{SETTING}', $1, false), set_config('#{BYPASS}', $2, false)", context)
      @tenant_context = context
    end
  end
end
