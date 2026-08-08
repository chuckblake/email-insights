# frozen_string_literal: true

class AppDemo::AiStreamJob < ApplicationJob
  include AiStreamable

  queue_as :default

  # @param chat_id [Integer] Chat record ID
  # @param message_id [Integer] The user message that triggered this
  def perform(chat_id, message_id)
    # Job idiom (docs/patterns/background-jobs.md): ids in, re-find inside the
    # job. Chat is the ownership ROOT here — it belongs_to :user only
    # optionally (anonymous demo chats have no owner; see chat.rb), so there is
    # no tenant association to re-find the chat itself through. The message IS
    # re-found through its owning chat association below: a message_id from a
    # different chat raises ActiveRecord::RecordNotFound instead of leaking
    # across conversations.
    @chat = Chat.find(chat_id)
    @chat.messages.find(message_id) # the triggering user message — existence check

    stream_ai_completion { build_raw_chat(@chat) }
  rescue => e
    surface_ai_stream_error(e) if @chat
    Rails.logger.error "[AppDemo::AiStreamJob] #{e.class}: #{e.message}"
  end

  private

  def build_raw_chat(chat)
    model_id = chat.chat_model_args[:model] rescue "claude-haiku-4-5"
    raw = RubyLLM.chat(model: model_id)
    raw.with_instructions("You are a helpful assistant in a demo app. Keep responses concise and friendly.")

    chat.messages.order(:created_at).each do |msg|
      next if msg.role == "system"
      raw.add_message(msg.to_llm)
    end

    raw
  end

  def stream_name
    "app_demo_ai_chat_#{@chat.id}"
  end

  # -- AiStreamable hooks ---------------------------------------------------

  def create_assistant_message
    @chat.messages.create!(role: :assistant, content: "")
  end

  def finalize_assistant_message(message, content)
    message.update!(content: content)
  end

  def broadcast_ai_typing(visible:)
    Turbo::StreamsChannel.broadcast_replace_to(
      stream_name,
      target: "ai-typing-indicator",
      partial: "app_demo/ai/typing_indicator",
      locals: { visible: visible }
    )
  end

  def broadcast_ai_message_inserted(message)
    Turbo::StreamsChannel.broadcast_append_to(
      stream_name,
      target: "ai-chat-messages",
      partial: "app_demo/ai/chat_message",
      locals: { message: message }
    )
  end

  def broadcast_ai_chunk(message, content)
    Turbo::StreamsChannel.broadcast_append_to(
      stream_name,
      target: "ai_message_#{message.id}_content",
      html: content
    )
  end

  def broadcast_ai_message_final(message, content)
    Turbo::StreamsChannel.broadcast_update_to(
      stream_name,
      target: "ai_message_#{message.id}_content",
      html: ApplicationController.helpers.simple_format(content)
    )
  end

  def broadcast_ai_stream_error(error_message)
    Turbo::StreamsChannel.broadcast_append_to(
      stream_name,
      target: "ai-chat-messages",
      html: <<~HTML
        <div class="bg-red-50 border border-red-200 rounded-lg p-3 text-sm text-red-700">
          #{ERB::Util.html_escape(error_message)}
        </div>
      HTML
    )
  end
end
