class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class

  # False while this model's table cannot be read: on a new, empty database
  # (db:schema:load, db:prepare) or when no database is reachable. The
  # Sortable/Filterable/Searchable declaration checks read column names while
  # the class loads, so they skip the column check in that case instead of
  # stopping the boot. With the table present, the checks run as usual.
  def self.table_ready?
    table_exists?
  rescue ActiveRecord::NoDatabaseError, ActiveRecord::ConnectionNotEstablished
    false
  end
end
