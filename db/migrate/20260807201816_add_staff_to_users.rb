class AddStaffToUsers < ActiveRecord::Migration[8.0]
  def change
    # Staff flag gates operator surfaces (admin panel, impersonation, engine
    # mounts behind AdminConstraint). It is deliberately separate from the
    # `role` enum, which carries product meaning (e.g. blog authors).
    add_column :users, :staff, :boolean, null: false, default: false
    add_index :users, :staff, where: "staff"
  end
end
