# frozen_string_literal: true

require "rails_helper"

RSpec.describe AppDemo::AiAskJob, type: :job do
  before do
    allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to)
  end

  describe "queuing" do
    it "enqueues on the default queue" do
      expect {
        AppDemo::AiAskJob.perform_later(1)
      }.to have_enqueued_job.on_queue("default")
    end
  end

  describe "#perform" do
    let(:response) do
      AppDemo::AiResponse.create!(
        method_name: "simple_ask",
        prompt_text: "What is Ruby?",
        status: "pending"
      )
    end

    context "simple_ask" do
      it "calls Ai::Client.ask and updates response" do
        allow(Ai::Client).to receive(:ask).and_return("Ruby is a programming language.")

        AppDemo::AiAskJob.perform_now(response.id)

        response.reload
        expect(response.status).to eq("completed")
        expect(response.response_text).to eq("Ruby is a programming language.")
        expect(response.duration_ms).to be_a(Integer)
      end
    end

    context "prompt_object with Summarizer" do
      let(:response) do
        AppDemo::AiResponse.create!(
          method_name: "prompt_object",
          prompt_text: "Long text to summarize",
          prompt_label: "Summarizer",
          status: "pending"
        )
      end

      it "creates a Summarizer prompt and calls Ai::Client.from_prompt" do
        client_double = double("Ai::Client", ask: "Summary result")
        allow(Ai::Client).to receive(:from_prompt).and_return(client_double)

        AppDemo::AiAskJob.perform_now(response.id)

        response.reload
        expect(response.status).to eq("completed")
        expect(response.response_text).to eq("Summary result")
      end
    end

    context "prompt_engine with the default greeting slug (repo prompt path)" do
      let(:response) do
        AppDemo::AiResponse.create!(
          method_name: "prompt_engine",
          prompt_text: "name: World\ntone: friendly",
          prompt_label: "app-demo-greeting",
          status: "pending"
        )
      end

      it "renders the repo prompt (canonical) and asks via Ai::Client" do
        client_double = double("Ai::Client", ask: "Hello World!")
        allow(Ai::Client).to receive(:from_rubyllm).and_return(client_double)
        allow(Ai::Prompt).to receive(:render).and_call_original

        AppDemo::AiAskJob.perform_now(response.id)

        expect(Ai::Prompt).to have_received(:render)
          .with("app_demo/greeting", name: "World", tone: "friendly")
        expect(Ai::Client).to have_received(:from_rubyllm)
          .with(hash_including(purpose: "app_demo.greeting"))

        response.reload
        expect(response.status).to eq("completed")
        expect(response.response_text).to eq("Hello World!")
      end
    end

    context "prompt_engine with an explicit custom slug (optional PromptEngine path)" do
      let(:response) do
        AppDemo::AiResponse.create!(
          method_name: "prompt_engine",
          prompt_text: "name: World",
          prompt_label: "custom-analysis",
          status: "pending"
        )
      end

      it "routes through Ai::Client.from_prompt_engine" do
        client_double = double("Ai::Client", ask: "Custom!")
        allow(Ai::Client).to receive(:from_prompt_engine).and_return(client_double)

        AppDemo::AiAskJob.perform_now(response.id)

        expect(Ai::Client).to have_received(:from_prompt_engine)
          .with("custom-analysis", { name: "World" })

        response.reload
        expect(response.status).to eq("completed")
        expect(response.response_text).to eq("Custom!")
      end
    end

    context "when an error occurs" do
      it "marks the response as failed" do
        allow(Ai::Client).to receive(:ask).and_raise(StandardError, "API timeout")

        AppDemo::AiAskJob.perform_now(response.id)

        response.reload
        expect(response.status).to eq("failed")
        expect(response.error_message).to include("API timeout")
      end
    end
  end
end
