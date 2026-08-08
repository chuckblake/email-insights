# frozen_string_literal: true

class AppDemo::AiPrompts::Summarizer
  include Ai::Promptable

  model "claude-haiku-4-5"
  temperature 0.3

  attr_reader :text_to_summarize

  def initialize(text_to_summarize:)
    @text_to_summarize = text_to_summarize
  end

  def system_prompt
    "You are a concise summarizer. Summarize the given text in 2-3 sentences. Be clear and direct."
  end

  def content
    "Please summarize the following text:\n\n#{text_to_summarize}"
  end
end
