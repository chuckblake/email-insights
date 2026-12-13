# frozen_string_literal: true

require "rails_helper"

# Instrumentation is prepended onto every Ai::Clients adapter — exercised here
# through the RubyLLM adapter (the default provider) with the gem mocked at
# the same level as the other client unit specs.
RSpec.describe Ai::Instrumentation do
  fixtures :accounts, :users

  let(:account) { accounts(:default_account) }
  let(:user) { users(:regular_user) }

  let(:mock_chat) { instance_double(RubyLLM::Chat) }
  let(:mock_message) do
    instance_double(RubyLLM::Message, content: "Hello!", blank?: false, tokens: RubyLLM::Tokens.new(input: 1000, output: 500))
  end

  before do
    allow(RubyLLM).to receive(:chat).and_return(mock_chat)
    allow(mock_chat).to receive(:with_temperature).and_return(mock_chat)
    allow(mock_chat).to receive(:with_instructions).and_return(mock_chat)
    allow(mock_chat).to receive(:with_tools).and_return(mock_chat)
    allow(mock_chat).to receive(:ask).and_return(mock_message)
  end

  def build_client(**options)
    Ai::Client.from_rubyllm(model: "claude-haiku-4-5", purpose: "summarize", **options)
  end

  describe "success path" do
    it "writes a succeeded AiCall row with provider, model, purpose, latency, tokens, and cost" do
      expect { build_client.ask("Hi") }.to change(AiCall, :count).by(1)

      call = AiCall.last
      expect(call).to be_succeeded
      expect(call.provider).to eq("ruby_llm")
      expect(call.model).to eq("claude-haiku-4-5")
      expect(call.purpose).to eq("summarize")
      expect(call.latency_ms).to be_a(Integer)
      expect(call.input_tokens).to eq(1000)
      expect(call.output_tokens).to eq(500)
      # haiku list price: 1000 in x $1/MTok + 500 out x $5/MTok = 3500 micro-USD
      expect(call.cost_micro_usd).to eq(3500)
      expect(call.error_class).to be_nil
    end

    it "attributes the explicit account and user" do
      build_client(account: account, user: user).ask("Hi")

      call = AiCall.last
      expect(call.account).to eq(account)
      expect(call.user).to eq(user)
    end

    it "resolves the account from the user when only a user is passed" do
      build_client(user: user).ask("Hi")

      expect(AiCall.last.account).to eq(user.account)
    end

    it "defaults purpose to ad_hoc when none is given" do
      Ai::Client.from_rubyllm(model: "claude-haiku-4-5").ask("Hi")

      expect(AiCall.last.purpose).to eq("ad_hoc")
    end

    it "records null tokens and cost when the response carries no usage data" do
      allow(mock_chat).to receive(:ask).and_return(instance_double(RubyLLM::Message, content: "Hi", blank?: false, tokens: nil))

      build_client.ask("Hi")

      call = AiCall.last
      expect(call.input_tokens).to be_nil
      expect(call.output_tokens).to be_nil
      expect(call.cost_micro_usd).to be_nil
    end

    it "records null cost (never an estimate) for models without a configured price" do
      Ai::Client.from_rubyllm(model: "experimental-model-x", purpose: "summarize").ask("Hi")

      call = AiCall.last
      expect(call.input_tokens).to eq(1000)
      expect(call.cost_micro_usd).to be_nil
    end
  end

  describe "failure path" do
    it "writes a failed AiCall row with the mapped error class and re-raises" do
      allow(mock_chat).to receive(:ask).and_raise(::Timeout::Error.new("slow"))

      expect {
        expect { build_client.ask("Hi") }.to raise_error(Ai::TimeoutError)
      }.to change(AiCall, :count).by(1)

      call = AiCall.last
      expect(call).to be_failed
      expect(call.error_class).to eq("Ai::TimeoutError")
      expect(call.cost_micro_usd).to be_nil
    end
  end

  describe "budget guard" do
    def with_budget(limit)
      original = Rails.application.config.x.ai.monthly_budget_micro_usd
      Rails.application.config.x.ai.monthly_budget_micro_usd = limit
      yield
    ensure
      Rails.application.config.x.ai.monthly_budget_micro_usd = original
    end

    it "blocks dispatch for an over-budget account and records the blocked attempt" do
      AiCall.create!(
        account: account, provider: "ruby_llm", model: "claude-haiku-4-5",
        purpose: "summarize", cost_micro_usd: 5_000, status: :succeeded
      )

      with_budget(1_000) do
        expect {
          expect { build_client(account: account).ask("Hi") }.to raise_error(Ai::BudgetExceededError)
        }.to change(AiCall, :count).by(1)
      end

      call = AiCall.last
      expect(call).to be_failed
      expect(call.error_class).to eq("Ai::BudgetExceededError")
      expect(mock_chat).not_to have_received(:ask)
    end

    it "never budget-limits accountless calls" do
      with_budget(1) do
        expect(build_client.ask("Hi")).to eq("Hello!")
      end
    end
  end

  describe "ledger resilience" do
    it "never lets a ledger failure break the AI call" do
      allow(AiCall).to receive(:create!).and_raise(StandardError, "db down")
      allow(Rails.logger).to receive(:error)

      expect(build_client.ask("Hi")).to eq("Hello!")
      expect(Rails.logger).to have_received(:error).with(/ledger write failed/)
    end
  end
end
