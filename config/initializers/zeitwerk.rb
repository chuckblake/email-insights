# frozen_string_literal: true

Rails.autoloaders.each do |autoloader|
  autoloader.inflector.inflect(
    "open_ai" => "OpenAI",
    "ruby_llm" => "RubyLLM"
  )
end
