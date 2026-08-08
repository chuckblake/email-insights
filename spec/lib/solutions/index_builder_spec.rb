require "rails_helper"

RSpec.describe Solutions::IndexBuilder do
  # Builds a synthetic solution file { path:, content: } from a field hash.
  # Arrays render as YAML block sequences; scalars render verbatim.
  def file(path:, **fields)
    lines = fields.flat_map do |key, value|
      value.is_a?(Array) ? ["#{key}:", *value.map { |item| "  - #{item.inspect}" }] : ["#{key}: #{value}"]
    end
    { path:, content: "---\n#{lines.join("\n")}\n---\n\n# Body\n" }
  end

  describe ".build" do
    context "grouping and headings" do
      it "groups entries under the correct category heading" do
        files = [
          file(path: "docs/solutions/runtime-errors/a-2026-01-01.md", title: "A", date: "2026-01-01"),
          file(path: "docs/solutions/workflow-issues/b-2026-01-02.md", title: "B", date: "2026-01-02")
        ]
        result = described_class.build(files:)
        expect(result.markdown).to include("## Runtime Errors")
        expect(result.markdown).to include("## Workflow Issues")
      end

      it "shows the entry count in the category heading" do
        files = [
          file(path: "docs/solutions/runtime-errors/a-2026-01-01.md", title: "A", date: "2026-01-01"),
          file(path: "docs/solutions/runtime-errors/b-2026-01-02.md", title: "B", date: "2026-01-02")
        ]
        result = described_class.build(files:)
        expect(result.markdown).to include("## Runtime Errors (2)")
      end

      it "renders (1) for a category with a single solution" do
        files = [
          file(path: "docs/solutions/build-errors/x-2026-01-01.md", title: "X", date: "2026-01-01")
        ]
        result = described_class.build(files:)
        expect(result.markdown).to include("## Build Errors (1)")
      end
    end

    context "entry format" do
      it "renders the title as the link text with the correct relative path" do
        files = [
          file(path: "docs/solutions/runtime-errors/foo-bar-2026-05-01.md",
               title: "Foo Bar Problem", date: "2026-05-01")
        ]
        result = described_class.build(files:)
        expect(result.markdown).to include(
          "- [Foo Bar Problem](runtime-errors/foo-bar-2026-05-01.md) — 2026-05-01"
        )
      end
    end

    context "deterministic ordering" do
      it "sorts categories alphabetically" do
        files = [
          file(path: "docs/solutions/workflow-issues/a-2026-01-01.md", title: "A", date: "2026-01-01"),
          file(path: "docs/solutions/architecture-patterns/b-2026-01-01.md", title: "B", date: "2026-01-01")
        ]
        result = described_class.build(files:)
        arch_pos = result.markdown.index("## Architecture Patterns")
        wf_pos   = result.markdown.index("## Workflow Issues")
        expect(arch_pos).to be < wf_pos
      end

      it "sorts entries within a category by date descending then title ascending" do
        files = [
          file(path: "docs/solutions/runtime-errors/older-2026-01-01.md", title: "Older", date: "2026-01-01"),
          file(path: "docs/solutions/runtime-errors/newer-b-2026-06-01.md", title: "Newer B", date: "2026-06-01"),
          file(path: "docs/solutions/runtime-errors/newer-a-2026-06-01.md", title: "Newer A", date: "2026-06-01")
        ]
        result = described_class.build(files:)
        newer_a_pos = result.markdown.index("Newer A")
        newer_b_pos = result.markdown.index("Newer B")
        older_pos   = result.markdown.index("Older")
        expect(newer_a_pos).to be < newer_b_pos  # A before B (title asc tiebreaker)
        expect(newer_b_pos).to be < older_pos     # newer before older (date desc)
      end
    end

    context "counts" do
      it "returns the correct solution_count and category_count" do
        files = [
          file(path: "docs/solutions/runtime-errors/a-2026-01-01.md", title: "A", date: "2026-01-01"),
          file(path: "docs/solutions/runtime-errors/b-2026-01-02.md", title: "B", date: "2026-01-02"),
          file(path: "docs/solutions/workflow-issues/c-2026-01-03.md", title: "C", date: "2026-01-03")
        ]
        result = described_class.build(files:)
        expect(result.solution_count).to eq(3)
        expect(result.category_count).to eq(2)
      end
    end

    context "skipping non-solution files" do
      it "ignores README.md files" do
        files = [
          { path: "docs/solutions/README.md", content: "# Not a solution\n" },
          file(path: "docs/solutions/runtime-errors/a-2026-01-01.md", title: "A", date: "2026-01-01")
        ]
        result = described_class.build(files:)
        expect(result.solution_count).to eq(1)
        expect(result.markdown).not_to include("# Not a solution")
      end

      it "ignores INDEX.md files" do
        files = [
          { path: "docs/solutions/INDEX.md", content: "# Generated index\n" },
          file(path: "docs/solutions/runtime-errors/a-2026-01-01.md", title: "A", date: "2026-01-01")
        ]
        result = described_class.build(files:)
        expect(result.solution_count).to eq(1)
      end

      it "skips files with no parseable frontmatter" do
        files = [
          { path: "docs/solutions/runtime-errors/no-fm.md", content: "# No frontmatter\n" },
          file(path: "docs/solutions/runtime-errors/ok-2026-01-01.md", title: "OK", date: "2026-01-01")
        ]
        result = described_class.build(files:)
        expect(result.solution_count).to eq(1)
      end
    end

    context "missing date" do
      it "sorts entries with a missing date last and renders (no date)" do
        files = [
          file(path: "docs/solutions/runtime-errors/dated-2026-05-01.md", title: "Dated", date: "2026-05-01"),
          { path: "docs/solutions/runtime-errors/undated.md",
            content: "---\ntitle: Undated\n---\n\n# Body\n" }
        ]
        result = described_class.build(files:)
        dated_pos   = result.markdown.index("Dated")
        undated_pos = result.markdown.index("Undated")
        expect(dated_pos).to be < undated_pos
        expect(result.markdown).to include("(no date)")
      end
    end

    context "index structure" do
      it "includes the generated-note header comment" do
        files = [
          file(path: "docs/solutions/runtime-errors/a-2026-01-01.md", title: "A", date: "2026-01-01")
        ]
        result = described_class.build(files:)
        expect(result.markdown).to include("Generated by `bin/index-solutions`")
      end

      it "includes a footer cross-link to README.md" do
        files = [
          file(path: "docs/solutions/runtime-errors/a-2026-01-01.md", title: "A", date: "2026-01-01")
        ]
        result = described_class.build(files:)
        expect(result.markdown).to include("[README.md](README.md)")
      end
    end
  end
end
