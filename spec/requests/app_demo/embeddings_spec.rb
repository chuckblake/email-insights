# frozen_string_literal: true

require "rails_helper"

RSpec.describe "AppDemo::Embeddings", type: :request do
  describe "POST /app_demo/ai/embed" do
    it "creates an Embedding record and enqueues EmbeddingJob" do
      expect {
        post embed_app_demo_ai_index_path, params: { content: "Hello embeddings", label: "test" }
      }.to change(AppDemo::Embedding, :count).by(1)
        .and have_enqueued_job(AppDemo::EmbeddingJob)

      record = AppDemo::Embedding.last
      expect(record.content).to eq("Hello embeddings")
      expect(record.label).to eq("test")
      expect(record.status).to eq("pending")
    end
  end
end
