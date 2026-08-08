# frozen_string_literal: true

# Generic streaming machinery for AI chat jobs: drives a streaming LLM
# completion and broadcasts it over Turbo Streams — chunk-by-chunk append,
# lazy assistant-message creation, finalization, and an error surface.
# Extracted from AppDemo::AiStreamJob; see docs/patterns/ai-streaming.md.
#
# The concern owns the streaming ALGORITHM; the including job owns the
# SPECIFICS (which record to create, which stream/targets/partials to
# broadcast) by implementing the hooks below.
#
#   class MyStreamJob < ApplicationJob
#     include AiStreamable
#
#     def perform(...)
#       @conversation = ... # whatever state the hooks need
#       stream_ai_completion(llm_chat)
#     rescue => e
#       surface_ai_stream_error(e)
#       Rails.logger.error "[MyStreamJob] #{e.class}: #{e.message}"
#     end
#   end
#
# `llm_chat` is any object exposing `complete { |chunk| ... }` where each chunk
# responds to #content (RubyLLM::Chat does).
module AiStreamable
  extend ActiveSupport::Concern

  private

  # Drives the completion:
  #   1. shows the typing indicator
  #   2. lazily creates the assistant message on the first content chunk
  #   3. broadcasts the message shell, hides typing, then appends each chunk
  #   4. finalizes: persists the full response and broadcasts the final render
  #   5. always ends with the typing indicator hidden
  #
  # Returns the assistant message (nil when the stream produced no content).
  #
  # Pass the chat directly, or a block that builds it — the block runs AFTER
  # the typing indicator is shown, so users see feedback while history is
  # being replayed into the chat:
  #
  #   stream_ai_completion { build_raw_chat(@chat) }
  def stream_ai_completion(llm_chat = nil, &block)
    broadcast_ai_typing(visible: true)
    llm_chat ||= block.call

    full_response = String.new
    assistant_message = nil
    inserted = false

    llm_chat.complete do |chunk|
      next if chunk.content.nil?

      full_response << chunk.content
      assistant_message ||= create_assistant_message

      unless inserted
        broadcast_ai_message_inserted(assistant_message)
        broadcast_ai_typing(visible: false)
        inserted = true
      end

      broadcast_ai_chunk(assistant_message, chunk.content)
    end

    if full_response.present? && assistant_message
      finalize_assistant_message(assistant_message, full_response)
      broadcast_ai_message_final(assistant_message, full_response)
    end

    broadcast_ai_typing(visible: false)
    assistant_message
  end

  # Error surface for the including job's rescue: hides the typing indicator
  # and broadcasts the failure to the user.
  def surface_ai_stream_error(error)
    broadcast_ai_typing(visible: false)
    broadcast_ai_stream_error("AI Error: #{error.message}")
  end

  # -- Hooks: the including job must implement these ------------------------

  # Create and return the (empty) assistant message record for this stream.
  def create_assistant_message
    raise NotImplementedError, "#{self.class}#create_assistant_message"
  end

  # Persist the completed response onto the assistant message.
  def finalize_assistant_message(message, content)
    raise NotImplementedError, "#{self.class}#finalize_assistant_message"
  end

  # Show/hide the typing indicator.
  def broadcast_ai_typing(visible:)
    raise NotImplementedError, "#{self.class}#broadcast_ai_typing"
  end

  # Insert the (empty) assistant message shell into the conversation UI.
  def broadcast_ai_message_inserted(message)
    raise NotImplementedError, "#{self.class}#broadcast_ai_message_inserted"
  end

  # Append one streamed chunk to the assistant message's content target.
  def broadcast_ai_chunk(message, content)
    raise NotImplementedError, "#{self.class}#broadcast_ai_chunk"
  end

  # Replace the chunk-by-chunk content with the final formatted render.
  def broadcast_ai_message_final(message, content)
    raise NotImplementedError, "#{self.class}#broadcast_ai_message_final"
  end

  # Surface an error message in the conversation UI.
  def broadcast_ai_stream_error(message)
    raise NotImplementedError, "#{self.class}#broadcast_ai_stream_error"
  end
end
