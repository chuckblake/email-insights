class CreateAppDemoEmbeddings < ActiveRecord::Migration[8.0]
  def change
    create_table :app_demo_embeddings do |t|
      t.text :content, null: false
      t.string :label
      t.vector :embedding, limit: 1536
      t.string :model, default: "text-embedding-3-small"
      t.string :status, default: "pending"
      t.text :error_message
      t.integer :duration_ms
      t.timestamps
    end
  end
end
