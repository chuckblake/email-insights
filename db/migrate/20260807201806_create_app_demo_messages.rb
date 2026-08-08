# frozen_string_literal: true

class CreateAppDemoMessages < ActiveRecord::Migration[8.0]
  def change
    create_table :app_demo_messages do |t|
      t.text :content, null: false
      t.string :author, null: false
      t.timestamps
    end
  end
end
