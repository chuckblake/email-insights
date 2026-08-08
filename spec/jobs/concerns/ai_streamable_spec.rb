# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiStreamable do
  let(:chunk_class) { Struct.new(:content) }

  # Test harness: records every hook invocation in order so the streaming
  # algorithm can be asserted without Turbo or a real LLM.
  let(:harness_class) do
    Class.new do
      include AiStreamable

      attr_reader :events

      def initialize
        @events = []
      end

      def run(llm_chat = nil, &block) = stream_ai_completion(llm_chat, &block)
      def run_error(error) = surface_ai_stream_error(error)

      private

      def create_assistant_message
        @events << [:create_message]
        "the-message"
      end

      def finalize_assistant_message(message, content) = @events << [:finalize, message, content]
      def broadcast_ai_typing(visible:) = @events << [:typing, visible]
      def broadcast_ai_message_inserted(message) = @events << [:inserted, message]
      def broadcast_ai_chunk(message, content) = @events << [:chunk, content]
      def broadcast_ai_message_final(message, content) = @events << [:final, content]
      def broadcast_ai_stream_error(message) = @events << [:error, message]
    end
  end

  let(:harness) { harness_class.new }

  def fake_chat(chunks)
    chat = Object.new
    chat.define_singleton_method(:complete) do |&block|
      chunks.each { |chunk| block.call(chunk) }
    end
    chat
  end

  describe "#stream_ai_completion" do
    it "shows typing, lazily creates the message on first content, streams chunks, then finalizes" do
      chat = fake_chat([chunk_class.new("Hel"), chunk_class.new(nil), chunk_class.new("lo")])

      result = harness.run(chat)

      expect(result).to eq("the-message")
      expect(harness.events).to eq([
        [:typing, true],
        [:create_message],
        [:inserted, "the-message"],
        [:typing, false],
        [:chunk, "Hel"],
        [:chunk, "lo"],
        [:finalize, "the-message", "Hello"],
        [:final, "Hello"],
        [:typing, false]
      ])
    end

    it "creates no message and skips finalization when the stream has no content" do
      result = harness.run(fake_chat([]))

      expect(result).to be_nil
      expect(harness.events).to eq([[:typing, true], [:typing, false]])
    end

    it "builds the chat via the block AFTER showing the typing indicator" do
      chat = fake_chat([])

      harness.run do
        harness.events << [:built]
        chat
      end

      expect(harness.events.first(2)).to eq([[:typing, true], [:built]])
    end
  end

  describe "#surface_ai_stream_error" do
    it "hides typing and broadcasts the error message" do
      harness.run_error(StandardError.new("boom"))

      expect(harness.events).to eq([
        [:typing, false],
        [:error, "AI Error: boom"]
      ])
    end
  end

  describe "hook contract" do
    it "raises NotImplementedError for unimplemented hooks" do
      bare = Class.new { include AiStreamable }.new

      expect { bare.send(:create_assistant_message) }.to raise_error(NotImplementedError)
      expect { bare.send(:broadcast_ai_typing, visible: true) }.to raise_error(NotImplementedError)
    end
  end

  it "backs AppDemo::AiStreamJob (when the app demo is installed)" do
    job = begin
      AppDemo::AiStreamJob
    rescue NameError
      skip "app demo not installed"
    end

    expect(job.include?(described_class)).to be(true)
  end
end
