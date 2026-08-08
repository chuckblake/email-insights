# frozen_string_literal: true

class AddStatusToAppDemoMessages < ActiveRecord::Migration[8.0]
  def change
    add_column :app_demo_messages, :status, :string, null: false, default: "active"
  end
end
