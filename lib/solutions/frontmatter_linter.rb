# frozen_string_literal: true

require "yaml"
require "date"

module Solutions
  # Validates the YAML frontmatter of a `docs/solutions/` learning against the
  # contract that `ce-compound` writes and `ce-learnings-researcher` reads. The
  # write→read loop matches on frontmatter metadata, so drift there fails
  # silently — a documented learning that never surfaces during planning. This
  # linter is the mechanical guard (see docs/solutions/README.md).
  #
  # Pure and Rails-free: `lint` takes an in-memory content string plus the file's
  # path and returns a Result of `errors` and `warnings`. All I/O (globbing,
  # reading, printing, exit codes) lives in `bin/lint-solutions`, so this module
  # is unit-testable from synthetic strings alone. Mirrors lib/worktree/status_name.rb.
  #
  # Contract derived from ce-compound references/schema.yaml v3.0.3
  # (~/.claude/plugins/cache/compound-engineering-plugin/.../ce-compound/references/schema.yaml).
  # That file lives in the plugin cache — versioned and absent in CI — so the
  # contract is vendored here as the single in-repo machine-readable source.
  # When the upstream schema changes, update these constants deliberately.
  module FrontmatterLinter
    Result = Data.define(:errors, :warnings) do
      def valid? = errors.empty?
    end

    # Keys every learning must carry (errors when missing). `module`/`date`/
    # `problem_type`/`component`/`severity` are schema.yaml's required set;
    # `title` is added because the researcher leans on it for recall.
    REQUIRED_KEYS = %w[module date problem_type component severity title].freeze

    # `problem_type` is the load-bearing field — it routes the directory and
    # determines the track — so its value is strictly enforced.
    BUG_PROBLEM_TYPES = %w[
      build_error test_failure runtime_error performance_issue database_issue
      security_issue ui_bug integration_issue logic_error
    ].freeze
    KNOWLEDGE_PROBLEM_TYPES = %w[
      best_practice documentation_gap workflow_issue developer_experience
      architecture_pattern design_pattern tooling_decision convention
    ].freeze
    PROBLEM_TYPES = (BUG_PROBLEM_TYPES + KNOWLEDGE_PROBLEM_TYPES).freeze

    # A small, universal closed set — also strictly enforced.
    SEVERITIES = %w[critical high medium low].freeze

    # Bug-track docs must carry these three (errors when missing). Their *values*
    # are warn-only (see warn-list constants below).
    BUG_REQUIRED_KEYS = %w[symptoms root_cause resolution_type].freeze

    DATE_RE = /\A\d{4}-\d{2}-\d{2}\z/

    # Warn-lists, NOT strict enums. The researcher reads these values verbatim
    # (it is told not to normalize), so a repo-coined value like
    # `root_cause: api_contract_drift` recalls exactly as well as an enum value
    # and carries more meaning. Unknown values emit a warning, never an error —
    # erroring here would enforce style at the cost of signal.
    COMPONENTS = %w[
      rails_model rails_controller rails_view service_object background_job
      database frontend_stimulus hotwire_turbo email_processing brief_system
      assistant authentication payments development_workflow testing_framework
      documentation tooling
    ].freeze
    # Recommended `module` vocabulary. LOCALLY OWNED — unlike COMPONENTS, this is NOT
    # vendored from ce-compound's schema.yaml, which types `module` as a free-text `string`. We
    # define this set in-repo (see docs/solutions/README.md) purely to keep recall tokens
    # clustering; it is warn-only by design. Do NOT promote it to an error, and do NOT delete it
    # to "match" the upstream free-text schema — the warn is the whole point. App-subsystem
    # tokens first (mirroring docs/ subsystems), then meta/tooling tokens for the repo's own
    # workflow learnings. Extend this list as the app grows real subsystems —
    # keep tokens short, singular-concept, and mirroring docs/ subsystem names.
    MODULES = %w[
      storage auth admin hotwire ai jobs email payments database
      skills workflow worktree ci testing config dependencies assets versioning
    ].freeze
    ROOT_CAUSES = %w[
      missing_association missing_include missing_index wrong_api scope_issue
      thread_violation async_timing memory_leak config_error logic_error
      test_isolation missing_validation missing_permission missing_workflow_step
      inadequate_documentation missing_tooling incomplete_setup
    ].freeze
    RESOLUTION_TYPES = %w[
      code_fix migration config_change test_fix dependency_update
      environment_setup workflow_improvement documentation_update
      tooling_addition seed_data_update
    ].freeze

    MAX_TAGS = 8
    MAX_SYMPTOMS = 5

    # @param content [String] the full markdown file contents
    # @param path [String] the file's path (used in messages and the category check)
    # @return [Result]
    def self.lint(content:, path:)
      errors = []
      warnings = []

      frontmatter = extract_frontmatter(content)
      if frontmatter.nil?
        errors << "#{path}: missing YAML frontmatter (the file must begin with a `---` block)"
        return Result.new(errors:, warnings:)
      end

      begin
        # Date must be permitted — unquoted `date: 2026-05-27` is a YAML timestamp,
        # which bare safe_load rejects. Other unexpected classes still raise → error.
        data = YAML.safe_load(frontmatter, permitted_classes: [Date, Time]) || {}
      rescue Psych::Exception => e
        errors << "#{path}: frontmatter is not valid/safe YAML (#{e.message})"
        return Result.new(errors:, warnings:)
      end

      unless data.is_a?(Hash)
        errors << "#{path}: frontmatter must be a mapping of `key: value` pairs"
        return Result.new(errors:, warnings:)
      end

      errors.concat(missing_required_key_errors(data, path))
      errors.concat(enum_errors(data, path))
      errors.concat(date_format_errors(data, frontmatter, path))
      errors.concat(category_errors(data, path))
      errors.concat(bug_track_errors(data, path))
      warnings.concat(open_vocab_warnings(data, path))

      Result.new(errors:, warnings:)
    end

    # Public: shared by Solutions::IndexBuilder. Returns the text between
    # the leading `---` fence and the next `\n---\n`, or nil when no frontmatter block.
    # Mirrors bin/sync-codex-skills's fence-parsing convention.
    def self.extract_frontmatter(content)
      return nil unless content.start_with?("---\n")

      end_idx = content.index("\n---\n", 4)
      return nil unless end_idx

      content[4...end_idx]
    end

    def self.missing_required_key_errors(data, path)
      REQUIRED_KEYS.reject { |key| present?(data[key]) }
                   .map { |key| "#{path}: missing required key `#{key}`" }
    end

    def self.enum_errors(data, path)
      errors = []
      problem_type = data["problem_type"]
      if present?(problem_type) && !PROBLEM_TYPES.include?(problem_type)
        errors << "#{path}: problem_type `#{problem_type}` is not a known value " \
                  "(expected one of: #{PROBLEM_TYPES.join(', ')})"
      end
      severity = data["severity"]
      if present?(severity) && !SEVERITIES.include?(severity)
        errors << "#{path}: severity `#{severity}` is not valid (expected one of: #{SEVERITIES.join(', ')})"
      end
      errors
    end

    # YAML normalizes `2026-5-1` into a valid Date, hiding the malformation, so we
    # validate the *raw* frontmatter line rather than the parsed value.
    def self.date_format_errors(data, frontmatter, path)
      return [] unless present?(data["date"])

      raw = frontmatter[/^date:[ \t]*(.+?)[ \t]*$/, 1]
      return [] if raw.nil?

      raw = raw.gsub(/\A["']|["']\z/, "")
      return [] if DATE_RE.match?(raw)

      ["#{path}: date `#{raw}` must match YYYY-MM-DD"]
    end

    def self.category_errors(data, path)
      category = data["category"]
      return [] unless present?(category)

      expected = File.basename(File.dirname(path))
      return [] if category.to_s == expected

      ["#{path}: category `#{category}` must equal the immediate parent directory `#{expected}`"]
    end

    # TRIPWIRE — backward-compatibility carve-out. The bug-track trio
    # (symptoms/root_cause/resolution_type) is REQUIRED only on bug-track docs.
    # On knowledge-track docs these fields are optional AND their values are not
    # enum-checked: legacy docs predating the track system carry them harmlessly,
    # and ce-compound's schema.yaml explicitly blesses that. Do NOT tighten this
    # (e.g. requiring the trio everywhere, or enum-checking root_cause on
    # knowledge docs) without first migrating the entire corpus.
    def self.bug_track_errors(data, path)
      return [] unless bug_track?(data["problem_type"])

      errors = []
      %w[root_cause resolution_type].each do |key|
        errors << "#{path}: missing required key `#{key}` (required on bug-track docs)" unless present?(data[key])
      end
      errors.concat(symptoms_errors(data["symptoms"], path))
      errors
    end

    def self.symptoms_errors(symptoms, path)
      if symptoms.nil?
        ["#{path}: missing required key `symptoms` (required on bug-track docs)"]
      elsif !symptoms.is_a?(Array)
        ["#{path}: symptoms must be a YAML array of 1–#{MAX_SYMPTOMS} items"]
      elsif symptoms.empty? || symptoms.length > MAX_SYMPTOMS
        ["#{path}: symptoms must have 1–#{MAX_SYMPTOMS} items (found #{symptoms.length})"]
      else
        []
      end
    end

    def self.open_vocab_warnings(data, path)
      warnings = []
      warnings.concat(unknown_value_warning(data, "module", MODULES, path))
      warnings.concat(unknown_value_warning(data, "component", COMPONENTS, path))
      if bug_track?(data["problem_type"])
        warnings.concat(unknown_value_warning(data, "root_cause", ROOT_CAUSES, path))
        warnings.concat(unknown_value_warning(data, "resolution_type", RESOLUTION_TYPES, path))
      end
      tags = data["tags"]
      if tags.is_a?(Array) && tags.length > MAX_TAGS
        warnings << "#{path}: tags has #{tags.length} items (recommended ≤ #{MAX_TAGS})"
      end
      warnings
    end

    def self.unknown_value_warning(data, key, known, path)
      value = data[key]
      return [] unless present?(value)
      return [] if known.include?(value)

      ["#{path}: #{key} `#{value}` is outside the known set (allowed; recorded as a warning)"]
    end

    def self.bug_track?(problem_type)
      BUG_PROBLEM_TYPES.include?(problem_type)
    end

    # A value is "present" when it is neither nil nor a blank/empty scalar or
    # collection. A YAML key written with no value parses to nil → treated as missing.
    def self.present?(value)
      return false if value.nil?
      return !value.strip.empty? if value.is_a?(String)
      return !value.empty? if value.respond_to?(:empty?)

      true
    end

    private_class_method :missing_required_key_errors, :enum_errors,
                         :date_format_errors, :category_errors, :bug_track_errors,
                         :symptoms_errors, :open_vocab_warnings, :unknown_value_warning,
                         :bug_track?, :present?
  end
end
