# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ai::Prompt do
  describe ".render" do
    it "renders the greeting prompt with its variables" do
      result = described_class.render("app_demo/greeting", name: "Ada", tone: "warm")

      expect(result).to include("Generate a personalized greeting for Ada.")
      expect(result).to include("Tone: warm")
    end

    it "renders the summarize prompt with text and word bound" do
      result = described_class.render("ai/summarize", text: "Ruby is great.", max_words: 25)

      expect(result).to include("at most 25 words")
      expect(result).to include("Ruby is great.")
    end

    it "accepts string keys" do
      result = described_class.render("app_demo/greeting", "name" => "Ada", "tone" => "warm")

      expect(result).to include("Ada")
    end

    it "raises MissingVariableError naming the missing variable" do
      expect {
        described_class.render("app_demo/greeting", name: "Ada")
      }.to raise_error(Ai::Prompt::MissingVariableError, /Missing variable :tone for prompt "app_demo\/greeting"/)
    end

    it "raises UnknownPromptError listing available prompts for unknown names" do
      expect {
        described_class.render("nope/missing", {})
      }.to raise_error(Ai::Prompt::UnknownPromptError, /Available prompts:.*ai\/summarize/)
    end

    it "rejects path traversal in prompt names" do
      expect {
        described_class.render("../../config/database", {})
      }.to raise_error(Ai::Prompt::UnknownPromptError)
    end
  end

  describe ".available" do
    it "lists repo prompts by name" do
      expect(described_class.available).to include("ai/summarize", "app_demo/greeting")
    end
  end

  describe "error hierarchy" do
    it "raises errors that are Ai::Error subclasses (handled at the same boundary)" do
      expect(Ai::Prompt::UnknownPromptError.ancestors).to include(Ai::Error)
      expect(Ai::Prompt::MissingVariableError.ancestors).to include(Ai::Error)
    end
  end
end
