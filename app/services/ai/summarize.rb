# frozen_string_literal: true

# Flagship AI capability: summarize a piece of text.
#
# This is the worked example for docs/patterns/ai-capability.md — a capability
# service object that composes the full AI platform:
#
#   - repo prompt (app/prompts/ai/summarize.text.erb) rendered via Ai::Prompt
#   - dispatch through Ai::Client (never a provider gem directly)
#   - AiCall ledger row with purpose "summarize" (written by the client layer)
#   - Ai::Budget honored when an account is passed (raises inside the client,
#     surfaced here as a failure Result)
#   - clean failure handling: callers get a Result, never an exception
#
#   result = Ai::Summarize.call(text: article_body, account: account, user: user)
#   result.success? ? result.summary : result.error
class Ai::Summarize
  MODEL = "claude-haiku-4-5"
  DEFAULT_MAX_WORDS = 100
  PURPOSE = "summarize"
  SYSTEM_PROMPT = "You are a precise summarizer. Respond with only the summary text — " \
                  "no preamble, no headings, no commentary."

  Result = Data.define(:summary, :error) do
    def success? = error.nil?
    def failure? = !success?
  end

  def self.call(text:, account: nil, user: nil, max_words: DEFAULT_MAX_WORDS)
    new(text: text, account: account, user: user, max_words: max_words).call
  end

  def initialize(text:, account: nil, user: nil, max_words: DEFAULT_MAX_WORDS)
    @text = text
    @account = account
    @user = user
    @max_words = max_words
  end

  def call
    raise Ai::InvalidRequestError, "text is required" if @text.blank?

    Result.new(summary: client.ask(prompt_text).to_s.strip, error: nil)
  rescue Ai::Error => e
    Rails.logger.error "[Ai::Summarize] #{e.class}: #{e.message}"
    Result.new(summary: nil, error: e)
  end

  private

  attr_reader :account, :user, :max_words

  def client
    Ai::Client.from_rubyllm(
      model: MODEL,
      system_prompt: SYSTEM_PROMPT,
      account: account,
      user: user,
      purpose: PURPOSE
    )
  end

  def prompt_text
    Ai::Prompt.render("ai/summarize", text: @text, max_words: max_words)
  end
end
