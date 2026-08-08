# frozen_string_literal: true

# PromptEngine import/export — the OPTIONAL prompt path.
#
# Repo prompts in app/prompts/ (rendered via Ai::Prompt) are the CANONICAL
# prompt store: one ERB file per prompt, versioned and reviewed like code.
# These tasks serve the optional PromptEngine path — db/data/prompts/*.yml
# <-> PromptEngine DB records — for prompts that business stakeholders need
# to iterate at runtime without a deploy. See app/prompts/README.md and
# docs/ai/prompt_engine.md.
namespace :prompts do
  PROMPTS_DIR = Rails.root.join("db/data/prompts")

  desc "Export prompts from database to YAML files. Usage: rake prompts:export [SLUG=name]"
  task export: :environment do
    FileUtils.mkdir_p(PROMPTS_DIR)

    prompts = if ENV["SLUG"]
      PromptEngine::Prompt.where(slug: ENV["SLUG"])
    else
      PromptEngine::Prompt.all
    end

    if prompts.empty?
      puts "No prompts found"
      exit 0
    end

    prompts.find_each do |prompt|
      data = {
        "name" => prompt.name,
        "slug" => prompt.slug,
        "description" => prompt.description,
        "model" => prompt.model,
        "temperature" => prompt.temperature,
        "max_tokens" => prompt.max_tokens,
        "json_mode" => prompt.json_mode,
        "status" => prompt.status,
        "system_message" => prompt.system_message,
        "content" => prompt.content
      }

      data["metadata"] = prompt.metadata if prompt.metadata.present?
      data["tools"] = prompt.tools if prompt.tools.present? && prompt.tools.any?

      if prompt.parameters.any?
        data["parameters"] = prompt.parameters.order(:position).map do |p|
          param = {
            "name" => p.name,
            "type" => p.parameter_type,
            "required" => p.required
          }
          param["description"] = p.description if p.description.present?
          param["default_value"] = p.default_value if p.default_value.present?
          param["example_value"] = p.example_value if p.example_value.present?
          param
        end
      end

      file_path = PROMPTS_DIR.join("#{prompt.slug}.yml")
      File.write(file_path, data.to_yaml)
      puts "Exported: #{prompt.slug}"
    end

    puts "\nPrompts exported to db/data/prompts/"
  end

  desc "Import prompts from YAML files to database. Usage: rake prompts:import [DRY_RUN=1]"
  task import: :environment do
    dry_run = ENV["DRY_RUN"] == "1"
    puts dry_run ? "DRY RUN - no changes will be made\n\n" : ""

    yaml_files = Dir.glob(PROMPTS_DIR.join("*.yml"))

    if yaml_files.empty?
      puts "No YAML files found in db/data/prompts/"
      exit 0
    end

    results = { created: 0, updated: 0, unchanged: 0, errors: 0 }

    yaml_files.each do |file_path|
      data = YAML.load_file(file_path)
      slug = data["slug"]

      prompt = PromptEngine::Prompt.find_or_initialize_by(slug: slug)
      is_new = prompt.new_record?

      yaml_metadata = data["metadata"].presence || {}
      yaml_tools = data["tools"].presence || []
      db_metadata = prompt.metadata.presence || {}
      db_tools = prompt.tools.presence || []

      prompt.assign_attributes(
        name: data["name"],
        description: data["description"],
        model: data["model"],
        temperature: data["temperature"],
        max_tokens: data["max_tokens"],
        json_mode: data["json_mode"],
        status: data["status"],
        system_message: data["system_message"],
        content: data["content"]
      )
      prompt.metadata = yaml_metadata if is_new || yaml_metadata != db_metadata
      prompt.tools = yaml_tools if is_new || yaml_tools != db_tools

      prompt_changed = prompt.changed?

      yaml_params = data["parameters"] || []
      db_params = prompt.persisted? ? prompt.parameters.order(:position).map do |p|
        {
          "name" => p.name,
          "type" => p.parameter_type,
          "required" => p.required,
          "description" => p.description,
          "default_value" => p.default_value,
          "example_value" => p.example_value
        }.compact
      end : []

      params_changed = yaml_params.map(&:compact) != db_params

      if !prompt_changed && !params_changed && !is_new
        puts "  #{slug} (unchanged)"
        results[:unchanged] += 1
        next
      end

      if dry_run
        changes = prompt.changes.keys.join(", ")
        changes = "parameters" if params_changed && changes.empty?
        changes = "#{changes}, parameters" if params_changed && changes.present?
        puts "  #{slug} (would #{is_new ? 'create' : 'update'}: #{changes})"
        results[is_new ? :created : :updated] += 1
        next
      end

      ActiveRecord::Base.transaction do
        prompt.save!

        if params_changed
          prompt.parameters.destroy_all
          yaml_params.each_with_index do |p, idx|
            prompt.parameters.create!(
              name: p["name"],
              parameter_type: p["type"],
              required: p["required"] || false,
              description: p["description"],
              default_value: p["default_value"],
              example_value: p["example_value"],
              position: idx
            )
          end
        end
      end

      status = is_new ? "created" : "updated"
      puts "  #{slug} (#{status})"
      results[is_new ? :created : :updated] += 1
    rescue => e
      puts "  #{slug}: #{e.message}"
      results[:errors] += 1
    end

    puts "\nSummary: #{results[:created]} created, #{results[:updated]} updated, #{results[:unchanged]} unchanged, #{results[:errors]} errors"
  end

  desc "Show diff between YAML files and database"
  task diff: :environment do
    yaml_files = Dir.glob(PROMPTS_DIR.join("*.yml"))

    if yaml_files.empty?
      puts "No YAML files found in db/data/prompts/"
      exit 0
    end

    yaml_files.each do |file_path|
      data = YAML.load_file(file_path)
      slug = data["slug"]
      prompt = PromptEngine::Prompt.find_by(slug: slug)

      if prompt.nil?
        puts "  #{slug} (new - not in database)"
        next
      end

      changes = []
      %w[name description model temperature max_tokens json_mode status system_message content].each do |attr|
        db_val = prompt.send(attr)
        yaml_val = data[attr]
        changes << attr if db_val != yaml_val
      end

      if changes.any?
        puts "  #{slug} (changed: #{changes.join(', ')})"
      else
        puts "  #{slug} (in sync)"
      end
    end
  end
end
