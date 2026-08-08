# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ai::Promptable do
  let(:basic_class) do
    Class.new do
      include Ai::Promptable

      def system_prompt = "You are helpful."
      def content = "Hello"
    end
  end

  let(:configured_class) do
    Class.new do
      include Ai::Promptable

      model "claude-sonnet-4-5"
      temperature 0.7
      provider :anthropic

      def system_prompt = "Custom"
      def content = "Test"
    end
  end

  let(:cache_class) do
    Class.new do
      include Ai::Promptable

      model "claude-sonnet-4-5"
      cache_content true

      def system_prompt = "Analyze"
      def content = "Cached"
    end
  end

  describe "class-level DSL" do
    it "sets model" do
      expect(configured_class.model).to eq("claude-sonnet-4-5")
    end

    it "sets temperature" do
      expect(configured_class.temperature).to eq(0.7)
    end

    it "sets provider" do
      expect(configured_class.provider).to eq(:anthropic)
    end

    it "returns nil for unconfigured values" do
      expect(basic_class.model).to be_nil
      expect(basic_class.temperature).to be_nil
      expect(basic_class.provider).to be_nil
    end
  end

  describe "instance readers" do
    it "defaults model to claude-haiku-4-5" do
      expect(basic_class.new.model).to eq("claude-haiku-4-5")
    end

    it "defaults provider to :ruby_llm" do
      expect(basic_class.new.provider).to eq(:ruby_llm)
    end

    it "defaults temperature to nil" do
      expect(basic_class.new.temperature).to be_nil
    end

    it "reads class-level values" do
      prompt = configured_class.new
      expect(prompt.model).to eq("claude-sonnet-4-5")
      expect(prompt.provider).to eq(:anthropic)
      expect(prompt.temperature).to eq(0.7)
    end
  end

  describe "cache_content?" do
    it "defaults to false" do
      expect(basic_class.new.cache_content?).to be false
    end

    it "returns true when set" do
      expect(cache_class.new.cache_content?).to be true
    end
  end

  describe "user and chat attr_accessors" do
    it "defaults user to nil" do
      expect(basic_class.new.user).to be_nil
    end

    it "defaults chat to nil" do
      expect(basic_class.new.chat).to be_nil
    end

    it "allows setting user" do
      prompt = basic_class.new
      user = double("User")
      prompt.user = user
      expect(prompt.user).to eq(user)
    end

    it "allows setting chat" do
      prompt = basic_class.new
      chat = double("Chat")
      prompt.chat = chat
      expect(prompt.chat).to eq(chat)
    end
  end

  describe "query methods" do
    it "is ephemeral when no user and no chat" do
      expect(basic_class.new).to be_ephemeral
    end

    it "is new_chat when user set" do
      prompt = basic_class.new
      prompt.user = double("User")
      expect(prompt).to be_new_chat
    end

    it "is persisted_chat when chat set" do
      prompt = basic_class.new
      prompt.chat = double("Chat")
      expect(prompt).to be_persisted_chat
    end

    it "uses_prompt_engine? is false without slug" do
      expect(basic_class.new.uses_prompt_engine?).to be false
    end
  end

  describe "system_prompt" do
    it "returns overridden value" do
      expect(basic_class.new.system_prompt).to eq("You are helpful.")
    end

    it "raises NotImplementedError when not overridden and no slug" do
      bare_class = Class.new { include Ai::Promptable }
      expect { bare_class.new.system_prompt }.to raise_error(NotImplementedError, /system_prompt must be defined/)
    end
  end

  describe "content" do
    it "returns overridden value" do
      expect(basic_class.new.content).to eq("Hello")
    end

    it "raises NotImplementedError when not overridden and no slug" do
      bare_class = Class.new { include Ai::Promptable }
      expect { bare_class.new.content }.to raise_error(NotImplementedError, /content must be defined/)
    end
  end

  describe "tools" do
    it "defaults to empty array" do
      expect(basic_class.new.tools).to eq([])
    end
  end

  describe "prompt_engine_variables" do
    it "defaults to empty hash" do
      expect(basic_class.new.prompt_engine_variables).to eq({})
    end
  end

  describe "account attr_accessor (AiCall ledger attribution)" do
    it "defaults to nil and is settable" do
      prompt = basic_class.new
      expect(prompt.account).to be_nil

      account = double("Account")
      prompt.account = account
      expect(prompt.account).to eq(account)
    end
  end

  describe "purpose (AiCall ledger)" do
    it "reads the class-level DSL value" do
      purposeful = Class.new do
        include Ai::Promptable
        purpose "summarize"
        def system_prompt = "Hi"
        def content = "Text"
      end

      expect(purposeful.new.purpose).to eq("summarize")
    end

    it "falls back to ad_hoc for anonymous classes with no purpose" do
      expect(basic_class.new.purpose).to eq("ad_hoc")
    end
  end
end
