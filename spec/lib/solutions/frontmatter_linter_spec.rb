require "rails_helper"

RSpec.describe Solutions::FrontmatterLinter do
  # Builds a full markdown file (frontmatter + body) from a field hash. Array
  # values render as a YAML block list; scalars render verbatim so malformed
  # values (bad dates, non-array symptoms) can be passed as raw strings.
  def build(fields)
    lines = fields.flat_map do |key, value|
      value.is_a?(Array) ? ["#{key}:", *value.map { |item| "  - #{item.inspect}" }] : ["#{key}: #{value}"]
    end
    "---\n#{lines.join("\n")}\n---\n\n# Body\n"
  end

  def lint(fields, path: "docs/solutions/workflow-issues/x.md")
    described_class.lint(content: build(fields), path:)
  end

  let(:valid_knowledge) do
    {
      "title" => "T", "module" => "workflow", "date" => "2026-05-27",
      "problem_type" => "workflow_issue", "component" => "development_workflow", "severity" => "medium"
    }
  end

  let(:valid_bug) do
    {
      "title" => "T", "module" => "database", "date" => "2026-05-27",
      "problem_type" => "runtime_error", "component" => "service_object", "severity" => "high",
      "symptoms" => ["boom"], "root_cause" => "config_error", "resolution_type" => "code_fix"
    }
  end

  describe ".lint" do
    it "accepts a well-formed knowledge-track doc" do
      result = lint(valid_knowledge)
      expect(result).to be_valid
      expect(result.warnings).to be_empty
    end

    it "accepts a well-formed bug-track doc" do
      result = lint(valid_bug, path: "docs/solutions/runtime-errors/x.md")
      expect(result).to be_valid
    end

    context "required keys" do
      %w[title module date problem_type component severity].each do |key|
        it "flags a missing `#{key}`" do
          result = lint(valid_knowledge.except(key))
          expect(result).not_to be_valid
          expect(result.errors).to include(a_string_including("missing required key `#{key}`"))
        end
      end
    end

    context "strict-value enums" do
      it "flags an unknown problem_type" do
        result = lint(valid_knowledge.merge("problem_type" => "design_decision"),
                      path: "docs/solutions/tooling-decisions/x.md")
        expect(result.errors).to include(a_string_including("problem_type `design_decision`"))
      end

      it "flags an invalid severity" do
        result = lint(valid_knowledge.merge("severity" => "blocker"))
        expect(result.errors).to include(a_string_including("severity `blocker`"))
      end
    end

    context "date format" do
      it "flags a non-zero-padded date" do
        result = lint(valid_knowledge.merge("date" => "2026-5-1"))
        expect(result.errors).to include(a_string_including("date `2026-5-1`"))
      end

      it "flags a non-date string" do
        result = lint(valid_knowledge.merge("date" => "May 2026"))
        expect(result.errors).to include(a_string_including("date `May 2026`"))
      end
    end

    context "category must match the directory" do
      it "flags a category carrying a path prefix" do
        result = lint(valid_knowledge.merge("category" => "docs/solutions/workflow-issues"))
        expect(result.errors).to include(a_string_including("category `docs/solutions/workflow-issues`"))
      end

      it "accepts a category equal to the immediate parent directory" do
        result = lint(valid_knowledge.merge("category" => "workflow-issues"))
        expect(result).to be_valid
      end

      it "compares against the immediate parent, not an ancestor" do
        result = lint(valid_knowledge.merge("category" => "sub"),
                      path: "docs/solutions/architecture-patterns/sub/x.md")
        expect(result).to be_valid
      end

      it "accepts an absent category" do
        expect(lint(valid_knowledge.except("category"))).to be_valid
      end
    end

    context "bug-track conditional fields" do
      it "flags a missing symptoms" do
        result = lint(valid_bug.except("symptoms"), path: "docs/solutions/runtime-errors/x.md")
        expect(result.errors).to include(a_string_including("missing required key `symptoms`"))
      end

      it "flags a missing root_cause" do
        result = lint(valid_bug.except("root_cause"), path: "docs/solutions/runtime-errors/x.md")
        expect(result.errors).to include(a_string_including("missing required key `root_cause`"))
      end

      it "flags a missing resolution_type" do
        result = lint(valid_bug.except("resolution_type"), path: "docs/solutions/runtime-errors/x.md")
        expect(result.errors).to include(a_string_including("missing required key `resolution_type`"))
      end

      it "flags an empty symptoms array" do
        result = lint(valid_bug.merge("symptoms" => "[]"), path: "docs/solutions/runtime-errors/x.md")
        expect(result.errors).to include(a_string_including("symptoms must have 1"))
      end

      it "flags symptoms that is not an array" do
        result = lint(valid_bug.merge("symptoms" => "just a string"), path: "docs/solutions/runtime-errors/x.md")
        expect(result.errors).to include(a_string_including("symptoms must be a YAML array"))
      end
    end

    context "open-vocabulary fields warn but do not fail" do
      it "warns on a root_cause outside the known set" do
        result = lint(valid_bug.merge("root_cause" => "api_contract_drift"),
                      path: "docs/solutions/integration-issues/x.md")
        expect(result).to be_valid
        expect(result.warnings).to include(a_string_including("root_cause `api_contract_drift`"))
      end

      it "warns on a resolution_type outside the known set" do
        result = lint(valid_bug.merge("resolution_type" => "vibes"),
                      path: "docs/solutions/integration-issues/x.md")
        expect(result).to be_valid
        expect(result.warnings).to include(a_string_including("resolution_type `vibes`"))
      end

      it "warns on a component outside the known set" do
        result = lint(valid_knowledge.merge("component" => "cpt_sync_promote"))
        expect(result).to be_valid
        expect(result.warnings).to include(a_string_including("component `cpt_sync_promote`"))
      end

      it "warns on a module outside the recommended vocabulary" do
        result = lint(valid_knowledge.merge("module" => "some_repo_coined_module"))
        expect(result).to be_valid
        expect(result.warnings).to include(a_string_including("module `some_repo_coined_module`"))
      end

      it "warns on more than eight tags" do
        result = lint(valid_knowledge.merge("tags" => (1..9).map { |n| "tag#{n}" }))
        expect(result).to be_valid
        expect(result.warnings).to include(a_string_including("tags has 9 items"))
      end
    end

    context "backward compatibility" do
      it "does not flag bug-track fields appearing on a knowledge-track doc" do
        result = lint(valid_knowledge.merge(
                        "symptoms" => ["friction"], "root_cause" => "anything_goes", "resolution_type" => "whatever"
                      ))
        expect(result).to be_valid
      end
    end

    context "malformed frontmatter" do
      it "flags a file with no frontmatter block" do
        result = described_class.lint(content: "# Just a heading\n", path: "docs/solutions/workflow-issues/x.md")
        expect(result.errors).to include(a_string_including("missing YAML frontmatter"))
      end

      it "flags frontmatter that is not valid YAML" do
        content = "---\ntitle: \"unterminated\nmodule: m\n---\n\n# Body\n"
        result = described_class.lint(content:, path: "docs/solutions/workflow-issues/x.md")
        expect(result.errors).to include(a_string_including("not valid/safe YAML"))
      end
    end
  end

  describe ".extract_frontmatter" do
    it "returns the text between the leading --- fence and the closing ---" do
      content = "---\ntitle: T\ndate: 2026-01-01\n---\n\n# Body\n"
      expect(described_class.extract_frontmatter(content)).to eq("title: T\ndate: 2026-01-01")
    end

    it "returns nil when the content does not start with a --- fence" do
      expect(described_class.extract_frontmatter("# No frontmatter\n")).to be_nil
    end

    it "returns nil when there is no closing --- fence" do
      expect(described_class.extract_frontmatter("---\ntitle: T\n")).to be_nil
    end
  end
end
