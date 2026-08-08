# frozen_string_literal: true

class AppDemo::AiPrompts::CodeReviewer
  include Ai::Promptable

  model "claude-haiku-4-5"
  temperature 0.2

  attr_reader :code

  def initialize(code:)
    @code = code
  end

  def system_prompt
    <<~PROMPT
      You are a code reviewer. Review the given code for:
      - Bugs or logic errors
      - Security concerns
      - Style improvements
      - Performance issues

      Be constructive and specific. Keep feedback concise.
    PROMPT
  end

  def content
    "Please review this code:\n\n```\n#{code}\n```"
  end
end
