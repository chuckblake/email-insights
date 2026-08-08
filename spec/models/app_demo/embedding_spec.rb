# frozen_string_literal: true

require "rails_helper"

# == Schema Information
#
# Table name: app_demo_embeddings
# Database name: primary
#
#  id            :bigint           not null, primary key
#  content       :text             not null
#  duration_ms   :integer
#  embedding     :vector(1536)
#  error_message :text
#  label         :string
#  model         :string           default("text-embedding-3-small")
#  status        :string           default("pending")
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#
RSpec.describe AppDemo::Embedding, type: :model do
  describe "validations" do
    it "requires content" do
      embedding = AppDemo::Embedding.new(content: nil)
      expect(embedding).not_to be_valid
      expect(embedding.errors[:content]).to include("can't be blank")
    end

    it "validates status inclusion" do
      embedding = AppDemo::Embedding.new(content: "hello", status: "bogus")
      expect(embedding).not_to be_valid
    end
  end

  describe "status helpers" do
    it "#completed?" do
      expect(AppDemo::Embedding.new(status: "completed")).to be_completed
    end

    it "#failed?" do
      expect(AppDemo::Embedding.new(status: "failed")).to be_failed
    end

    it "#processing?" do
      expect(AppDemo::Embedding.new(status: "processing")).to be_processing
    end
  end

  describe "nearest neighbor search" do
    it "returns records ordered by cosine distance" do
      # Create three embeddings with known vectors.
      # Use 1536-dimensional vectors with simple patterns:
      #   - "target" is all zeros except [1.0] at index 0
      #   - "close" is all zeros except [0.9, 0.1] at indices 0-1
      #   - "far" is all zeros except [0.0, 1.0] at index 1
      base = Array.new(1536, 0.0)

      target_vec = base.dup.tap { |v| v[0] = 1.0 }
      close_vec  = base.dup.tap { |v| v[0] = 0.9; v[1] = 0.1 }
      far_vec    = base.dup.tap { |v| v[1] = 1.0 }

      target = AppDemo::Embedding.create!(content: "target", embedding: target_vec, status: "completed")
      close  = AppDemo::Embedding.create!(content: "close",  embedding: close_vec,  status: "completed")
      far    = AppDemo::Embedding.create!(content: "far",    embedding: far_vec,    status: "completed")

      results = target.nearest_neighbors(:embedding, distance: :cosine).limit(2)

      expect(results.first).to eq(close)
      expect(results.last).to eq(far)
    end

    it "#find_similar returns empty relation for non-completed records" do
      pending_record = AppDemo::Embedding.create!(content: "test", status: "pending")
      expect(pending_record.find_similar).to be_empty
    end
  end

  describe ".completed" do
    it "returns only completed embeddings" do
      completed = AppDemo::Embedding.create!(content: "done", status: "completed", embedding: Array.new(1536, 0.1))
      pending   = AppDemo::Embedding.create!(content: "wait", status: "pending")

      expect(AppDemo::Embedding.completed).to include(completed)
      expect(AppDemo::Embedding.completed).not_to include(pending)
    end
  end
end
