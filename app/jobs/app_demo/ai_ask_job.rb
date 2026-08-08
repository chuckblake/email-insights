# frozen_string_literal: true

class AppDemo::AiAskJob < ApplicationJob
  include BackgroundBroadcastable

  queue_as :default

  STREAM = :app_demo_ai

  # Default slug for the greeting demo card. The default path renders the
  # repo prompt (canonical); an explicit non-default slug routes through
  # PromptEngine (optional secondary path). See app/prompts/README.md.
  DEFAULT_GREETING_SLUG = "app-demo-greeting"

  # System message migrated from db/data/prompts/app-demo-greeting.yml —
  # the content template lives in app/prompts/app_demo/greeting.text.erb.
  GREETING_SYSTEM_PROMPT = <<~PROMPT.strip
    You are a friendly assistant in a demo application. Generate warm, creative greetings.
    Keep responses short (2-3 sentences max).
  PROMPT

  # @param response_id [Integer] AppDemo::AiResponse record ID
  def perform(response_id)
    response = AppDemo::AiResponse.find(response_id)
    response.update!(status: "processing")

    broadcast_replace STREAM,
      target: "ai_response_#{response.id}",
      partial: "app_demo/ai/response_card",
      locals: { response: response }

    started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)

    result = case response.method_name
    when "simple_ask"
      Ai::Client.ask(response.prompt_text)
    when "prompt_object"
      run_prompt_object(response)
    when "prompt_engine"
      run_prompt_engine(response)
    end

    elapsed_ms = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at) * 1000).round

    response.update!(
      response_text: result,
      status: "completed",
      duration_ms: elapsed_ms,
      model: determine_model(response)
    )

    broadcast_replace STREAM,
      target: "ai_response_#{response.id}",
      partial: "app_demo/ai/response_card",
      locals: { response: response }
  rescue => e
    response&.update!(status: "failed", error_message: "#{e.class}: #{e.message}")

    if response
      broadcast_replace STREAM,
        target: "ai_response_#{response.id}",
        partial: "app_demo/ai/response_card",
        locals: { response: response }
    end
  end

  private

  def run_prompt_object(response)
    prompt_class = response.prompt_label

    case prompt_class
    when "Summarizer"
      prompt = AppDemo::AiPrompts::Summarizer.new(text_to_summarize: response.prompt_text)
    when "CodeReviewer"
      prompt = AppDemo::AiPrompts::CodeReviewer.new(code: response.prompt_text)
    else
      raise "Unknown prompt class: #{prompt_class}"
    end

    Ai::Client.from_prompt(prompt).ask
  end

  def run_prompt_engine(response)
    slug = response.prompt_label.presence || DEFAULT_GREETING_SLUG
    variables = parse_variables(response.prompt_text)

    # Repo prompts (app/prompts/) are canonical — the default greeting renders
    # from the repo. PromptEngine stays wired as the optional secondary path:
    # an explicit non-default slug still routes through it when installed.
    if slug != DEFAULT_GREETING_SLUG && defined?(PromptEngine)
      Ai::Client.from_prompt_engine(slug, variables).ask
    else
      run_repo_greeting(variables)
    end
  end

  def run_repo_greeting(variables)
    rendered = Ai::Prompt.render(
      "app_demo/greeting",
      name: variables[:name].presence || "World",
      tone: variables[:tone].presence || "friendly"
    )

    Ai::Client.from_rubyllm(
      model: "claude-haiku-4-5",
      temperature: 0.7,
      system_prompt: GREETING_SYSTEM_PROMPT,
      purpose: "app_demo.greeting"
    ).ask(rendered)
  end

  def parse_variables(text)
    vars = {}
    text.each_line do |line|
      if line =~ /\A\s*(\w+)\s*:\s*(.+)/
        vars[$1.to_sym] = $2.strip
      end
    end
    vars.presence || { input: text }
  end

  def determine_model(response)
    case response.method_name
    when "simple_ask" then Ai::Client::DEFAULT_MODEL
    when "prompt_object"
      case response.prompt_label
      when "Summarizer" then "claude-haiku-4-5"
      when "CodeReviewer" then "claude-haiku-4-5"
      end
    when "prompt_engine" then "claude-haiku-4-5"
    end
  end
end
