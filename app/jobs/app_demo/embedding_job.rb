# frozen_string_literal: true

class AppDemo::EmbeddingJob < ApplicationJob
  include BackgroundBroadcastable

  queue_as :default

  STREAM = :app_demo_ai

  def perform(embedding_id)
    record = AppDemo::Embedding.find(embedding_id)
    record.update!(status: "processing")

    broadcast_replace STREAM,
      target: "embedding_status_#{record.id}",
      partial: "app_demo/ai/embedding_result",
      locals: { embedding: record, search_results: [] }

    started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)

    response = RubyLLM.embed(record.content, model: record.model)
    vector = response.vectors

    elapsed_ms = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at) * 1000).round

    record.update!(
      embedding: vector,
      status: "completed",
      duration_ms: elapsed_ms
    )

    broadcast_replace STREAM,
      target: "embedding_status_#{record.id}",
      partial: "app_demo/ai/embedding_result",
      locals: { embedding: record, search_results: [] }
  rescue => e
    record&.update!(status: "failed", error_message: "#{e.class}: #{e.message}")

    if record
      broadcast_replace STREAM,
        target: "embedding_status_#{record.id}",
        partial: "app_demo/ai/embedding_result",
        locals: { embedding: record, search_results: [] }
    end
  end
end
