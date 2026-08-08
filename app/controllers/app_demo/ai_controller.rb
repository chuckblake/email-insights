# frozen_string_literal: true

module AppDemo
  class AiController < BaseController
    def index
      @responses = AppDemo::AiResponse.recent.to_a
      @chat = find_or_create_chat
      @chat_messages = @chat.messages.order(:created_at)
      @embeddings = AppDemo::Embedding.recent.to_a
    end

    # POST /app_demo/ai/ask
    def ask
      @response = AppDemo::AiResponse.create!(
        method_name: "simple_ask",
        prompt_text: params[:prompt_text],
        prompt_label: "Simple Ask",
        status: "pending"
      )

      AppDemo::AiAskJob.perform_later(@response.id)
      render_response_card("simple_ask_response")
    end

    # POST /app_demo/ai/prompt_object
    def prompt_object
      @response = AppDemo::AiResponse.create!(
        method_name: "prompt_object",
        prompt_text: params[:prompt_text],
        prompt_label: params[:prompt_class],
        status: "pending"
      )

      AppDemo::AiAskJob.perform_later(@response.id)
      render_response_card("prompt_object_response")
    end

    # POST /app_demo/ai/prompt_engine
    def prompt_engine
      @response = AppDemo::AiResponse.create!(
        method_name: "prompt_engine",
        prompt_text: params[:prompt_text],
        prompt_label: params[:slug].presence || "app-demo-greeting",
        status: "pending"
      )

      AppDemo::AiAskJob.perform_later(@response.id)
      render_response_card("prompt_engine_response")
    end

    # POST /app_demo/ai/chat
    def chat
      @chat = Chat.find(params[:chat_id])

      message = @chat.messages.create!(
        role: :user,
        content: params[:message]
      )

      AppDemo::AiStreamJob.perform_later(@chat.id, message.id)

      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.append(
            "ai-chat-messages",
            partial: "app_demo/ai/chat_message",
            locals: { message: message }
          )
        end
        format.html { redirect_to app_demo_ai_index_path }
      end
    end

    # POST /app_demo/ai/new_chat
    def new_chat
      @chat = Chat.create!(user: current_user)
      redirect_to app_demo_ai_index_path, notice: "New chat started."
    end

    # DELETE /app_demo/ai/clear_chat
    def clear_chat
      @chat = Chat.find(params[:chat_id])
      @chat.messages.destroy_all

      redirect_to app_demo_ai_index_path, notice: "Chat cleared."
    end

    # POST /app_demo/ai/embed
    def embed
      @embedding = AppDemo::Embedding.create!(
        content: params[:content],
        label: params[:label].presence,
        status: "pending"
      )

      AppDemo::EmbeddingJob.perform_later(@embedding.id)

      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.prepend(
            "embeddings_list",
            partial: "app_demo/ai/embedding_result",
            locals: { embedding: @embedding, search_results: [] }
          )
        end
        format.html { redirect_to app_demo_ai_index_path }
      end
    end

    # POST /app_demo/ai/search
    def search
      query_text = params[:query]

      # Generate embedding for the query text
      response = RubyLLM.embed(query_text, model: "text-embedding-3-small")
      query_vector = response.vectors

      # Find nearest neighbors using the query vector directly
      @results = AppDemo::Embedding.completed
        .nearest_neighbors(:embedding, query_vector, distance: :cosine)
        .limit(5)

      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.update(
            "search_results",
            partial: "app_demo/ai/search_results",
            locals: { results: @results, query: query_text }
          )
        end
        format.html { redirect_to app_demo_ai_index_path }
      end
    end

    # DELETE /app_demo/ai/clear_responses
    def clear_responses
      AppDemo::AiResponse.destroy_all

      redirect_to app_demo_ai_index_path, notice: "Responses cleared."
    end

    private

    def render_response_card(target)
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.update(
            target,
            partial: "app_demo/ai/response_card",
            locals: { response: @response }
          )
        end
        format.html { redirect_to app_demo_ai_index_path }
      end
    end

    def find_or_create_chat
      if current_user
        Chat.where(user: current_user).order(updated_at: :desc).first ||
          Chat.create!(user: current_user)
      else
        Chat.where(user_id: nil).order(updated_at: :desc).first ||
          Chat.create!
      end
    end
  end
end
