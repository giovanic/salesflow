require Rails.root.join("lib/row_level_security")

ActiveSupport.on_load(:active_record_postgresqladapter) { prepend RowLevelSecurity::ConnectionContext }
ActiveRecord::Tasks::DatabaseTasks.singleton_class.prepend(RowLevelSecurity::DatabaseTasks)
