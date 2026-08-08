# frozen_string_literal: true

# Repo-versioned prompt renderer — the CANONICAL prompt store for this app.
# Prompts are ERB templates in app/prompts/, one file per prompt, reviewed and
# versioned like code (see app/prompts/README.md). PromptEngine remains the
# optional secondary path for DB-managed prompts.
#
#   Ai::Prompt.render("ai/summarize", text: long_text, max_words: 100)
#   Ai::Prompt.render("app_demo/greeting", name: "Ada", tone: "warm")
#
# Rendering is strict:
#   - unknown prompt names raise UnknownPromptError listing available prompts
#   - a template referencing a variable that wasn't passed raises
#     MissingVariableError naming the variable
#
# Note: prompt classes (e.g. Ai::Prompt::MyAnalysis with Ai::Promptable) may
# still be namespaced under Ai::Prompt — nesting under this class is valid Ruby.
class Ai::Prompt
  EXTENSION = ".text.erb"

  class UnknownPromptError < Ai::Error; end
  class MissingVariableError < Ai::Error; end

  def self.render(name, variables = {})
    new(name).render(variables)
  end

  def self.available
    Dir.glob(root.join("**", "*#{EXTENSION}"))
      .map { |path| path.delete_prefix("#{root}/").delete_suffix(EXTENSION) }
      .sort
  end

  def self.root
    Rails.root.join("app/prompts")
  end

  attr_reader :name

  def initialize(name)
    @name = name.to_s
  end

  def render(variables = {})
    template.result_with_hash(variables.symbolize_keys)
  rescue NameError => e
    raise MissingVariableError,
      "Missing variable :#{e.name} for prompt #{name.inspect} — " \
      "pass it to Ai::Prompt.render(#{name.inspect}, #{e.name}: ...)"
  end

  private

  def path
    self.class.root.join("#{name}#{EXTENSION}")
  end

  def template
    unless valid_name? && File.exist?(path)
      raise UnknownPromptError,
        "Unknown prompt #{name.inspect}. Available prompts: #{self.class.available.join(', ')}"
    end

    ERB.new(File.read(path), trim_mode: "-")
  end

  # Prompt names are relative paths under app/prompts/ — reject traversal.
  def valid_name? = name.present? && !name.include?("..") && !name.start_with?("/")
end
