class CreateAppDemoAiResponses < ActiveRecord::Migration[8.0]
  def change
    create_table :app_demo_ai_responses do |t|
      t.string :method_name, null: false
      t.string :prompt_label
      t.text :prompt_text, null: false
      t.text :response_text
      t.string :model
      t.string :status, default: "pending"
      t.text :error_message
      t.integer :duration_ms
      t.timestamps
    end
  end
end
