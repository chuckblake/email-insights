# frozen_string_literal: true

require "rails_helper"

RSpec.describe AppDemo::AiStreamJob, type: :job do
  before do
    allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to)
    allow(Turbo::StreamsChannel).to receive(:broadcast_before_to)
    allow(Turbo::StreamsChannel).to receive(:broadcast_append_to)
    allow(Turbo::StreamsChannel).to receive(:broadcast_update_to)
  end

  describe "queuing" do
    it "enqueues on the default queue" do
      expect {
        AppDemo::AiStreamJob.perform_later(1, 1)
      }.to have_enqueued_job.on_queue("default")
    end
  end

  describe "#perform" do
    let(:chat) { Chat.create! }
    let(:user_message) { chat.messages.create!(role: :user, content: "Hello") }

    it "broadcasts typing indicator and streams response" do
      fake_chat = double("RubyLLM::Chat")
      allow(RubyLLM).to receive(:chat).and_return(fake_chat)
      allow(fake_chat).to receive(:with_instructions).and_return(fake_chat)
      allow(fake_chat).to receive(:add_message).and_return(fake_chat)

      # Simulate streaming: yield chunks
      allow(fake_chat).to receive(:complete) do |&block|
        chunk1 = double("Chunk", content: "Hello ")
        chunk2 = double("Chunk", content: "there!")
        block.call(chunk1)
        block.call(chunk2)
      end

      AppDemo::AiStreamJob.perform_now(chat.id, user_message.id)

      # Should have created an assistant message
      assistant_msg = chat.messages.where(role: :assistant).last
      expect(assistant_msg).to be_present
      expect(assistant_msg.content).to eq("Hello there!")
    end

    context "when an error occurs" do
      it "broadcasts error and hides typing indicator" do
        allow(RubyLLM).to receive(:chat).and_raise(StandardError, "Connection failed")

        AppDemo::AiStreamJob.perform_now(chat.id, user_message.id)

        expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to)
          .with("app_demo_ai_chat_#{chat.id}", hash_including(target: "ai-typing-indicator"))
          .at_least(:once)
        expect(Turbo::StreamsChannel).to have_received(:broadcast_append_to)
          .with("app_demo_ai_chat_#{chat.id}", hash_including(target: "ai-chat-messages"))
      end
    end
  end
end
