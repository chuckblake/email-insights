# frozen_string_literal: true

require "rails_helper"

RSpec.describe "AppDemo::Ai", type: :request do
  describe "GET /app_demo/ai" do
    it "renders the AI demo page" do
      get app_demo_ai_index_path
      expect(response).to have_http_status(:ok)
    end
  end

  describe "POST /app_demo/ai/ask" do
    it "creates an AiResponse and enqueues AiAskJob" do
      expect {
        post ask_app_demo_ai_index_path, params: { prompt_text: "Hello AI" }
      }.to change(AppDemo::AiResponse, :count).by(1)
        .and have_enqueued_job(AppDemo::AiAskJob)

      response_record = AppDemo::AiResponse.last
      expect(response_record.method_name).to eq("simple_ask")
      expect(response_record.prompt_text).to eq("Hello AI")
      expect(response_record.status).to eq("pending")
    end
  end

  describe "POST /app_demo/ai/prompt_object" do
    it "creates an AiResponse with prompt_object method" do
      expect {
        post prompt_object_app_demo_ai_index_path, params: {
          prompt_text: "Some code to review",
          prompt_class: "CodeReviewer"
        }
      }.to change(AppDemo::AiResponse, :count).by(1)
        .and have_enqueued_job(AppDemo::AiAskJob)

      response_record = AppDemo::AiResponse.last
      expect(response_record.method_name).to eq("prompt_object")
      expect(response_record.prompt_label).to eq("CodeReviewer")
    end
  end

  describe "POST /app_demo/ai/prompt_engine" do
    it "creates an AiResponse with prompt_engine method" do
      expect {
        post prompt_engine_app_demo_ai_index_path, params: {
          prompt_text: "name: World\ntone: friendly",
          slug: "app-demo-greeting"
        }
      }.to change(AppDemo::AiResponse, :count).by(1)
        .and have_enqueued_job(AppDemo::AiAskJob)

      response_record = AppDemo::AiResponse.last
      expect(response_record.method_name).to eq("prompt_engine")
      expect(response_record.prompt_label).to eq("app-demo-greeting")
    end
  end

  describe "POST /app_demo/ai/chat" do
    it "creates a user message and enqueues AiStreamJob" do
      chat = Chat.create!

      expect {
        post chat_app_demo_ai_index_path, params: {
          chat_id: chat.id,
          message: "Hello streaming"
        }
      }.to change(chat.messages, :count).by(1)
        .and have_enqueued_job(AppDemo::AiStreamJob)
    end
  end

  describe "POST /app_demo/ai/new_chat" do
    it "creates a new chat and redirects" do
      expect {
        post new_chat_app_demo_ai_index_path
      }.to change(Chat, :count).by(1)

      expect(response).to redirect_to(app_demo_ai_index_path)
    end
  end

  describe "DELETE /app_demo/ai/clear_chat" do
    it "destroys all messages in a chat" do
      chat = Chat.create!
      chat.messages.create!(role: :user, content: "test")

      expect {
        delete clear_chat_app_demo_ai_index_path, params: { chat_id: chat.id }
      }.to change(chat.messages, :count).to(0)

      expect(response).to redirect_to(app_demo_ai_index_path)
    end
  end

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

  describe "DELETE /app_demo/ai/clear_responses" do
    it "destroys all AiResponse records" do
      AppDemo::AiResponse.create!(method_name: "simple_ask", prompt_text: "test", status: "completed")

      expect {
        delete clear_responses_app_demo_ai_index_path
      }.to change(AppDemo::AiResponse, :count).to(0)

      expect(response).to redirect_to(app_demo_ai_index_path)
    end
  end
end
