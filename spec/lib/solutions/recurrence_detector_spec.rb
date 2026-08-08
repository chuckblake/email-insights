require "rails_helper"

RSpec.describe Solutions::RecurrenceDetector do
  # A solution doc that recorded one recurrence: a primary incident plus one
  # "## Also seen on" section, and an up-link to a convention. Mirrors the shape of
  # docs/solutions/ui-bugs/turbo-frame-content-missing-...md (the worked example).
  def solution(path:, title: "T", body: nil, occurrences: 2, convention: nil)
    body ||= begin
      also = (occurrences - 1).times.map { |i| "## Also seen on: case #{i + 1} (APP-#{60 + i})\n\ntext\n" }
      conv = convention ? "\nConvention: `#{convention}`\n" : ""
      "# #{title}\n\nprimary incident (APP-50)\n#{conv}\n#{also.join("\n")}"
    end
    { path:, title:, body: }
  end

  def convention(path:, links_to: nil)
    body = "# Rule\n"
    body += "See [`#{links_to}`](../../#{links_to}) for the failure mode.\n" if links_to
    { path:, body: }
  end

  describe ".detect" do
    it "returns nothing for an empty corpus" do
      expect(described_class.detect(solutions: [], conventions: [])).to eq([])
    end

    it "does not flag a single-incident doc (no '## Also seen on')" do
      docs = [solution(path: "docs/solutions/runtime-errors/one-off.md", occurrences: 1)]
      expect(described_class.detect(solutions: docs, conventions: [])).to eq([])
    end

    it "detects a within-doc recurrence (primary + one 'Also seen on') as 2 occurrences" do
      docs = [solution(path: "docs/solutions/ui-bugs/content-missing.md", occurrences: 2)]

      result = described_class.detect(solutions: docs, conventions: [])

      expect(result.size).to eq(1)
      expect(result.first.occurrences).to eq(2)
    end

    it "counts each 'Also seen on' section as an additional incident" do
      docs = [solution(path: "docs/solutions/ui-bugs/thrice.md", occurrences: 3)]
      expect(described_class.detect(solutions: docs, conventions: []).first.occurrences).to eq(3)
    end

    context "promotion state (the bidirectional-link check)" do
      let(:sol_path) { "docs/solutions/ui-bugs/content-missing.md" }
      let(:conv_path) { "docs/conventions/hotwire/turbo_frames.md" }
      let(:docs) { [solution(path: sol_path, occurrences: 2, convention: conv_path)] }

      it "FLAGS a recurred class when the referenced convention does NOT link back (pre-promotion)" do
        conventions = [convention(path: conv_path, links_to: nil)]

        recurrence = described_class.detect(solutions: docs, conventions: conventions).first

        expect(recurrence.promoted?).to be(false)
        expect(recurrence.flagged?).to be(true)
        expect(recurrence.convention_refs).to include(conv_path)
      end

      it "does NOT flag once the convention links back to the doc (loop closed — the post-U1 state)" do
        conventions = [convention(path: conv_path, links_to: sol_path)]

        recurrence = described_class.detect(solutions: docs, conventions: conventions).first

        expect(recurrence.promoted?).to be(true)
        expect(recurrence.flagged?).to be(false)
      end
    end

    it "keeps distinct docs as distinct classes — never fuses them by shared component/tag" do
      # The real corpus trap: the Turbo-frame ui_bug doc and the broadcast runtime_error doc both
      # share component hotwire_turbo and the generic `hotwire` tag, but are different bug classes.
      # Within-doc counting keys on the doc, so they can never be merged (see docs/solutions/README.md).
      turbo = solution(path: "docs/solutions/ui-bugs/content-missing.md", title: "Content missing", occurrences: 2)
      broadcast = solution(path: "docs/solutions/runtime-errors/nested-partial-broadcast.md",
                           title: "Nested partial broadcast", occurrences: 1)

      result = described_class.detect(solutions: [turbo, broadcast], conventions: [])

      expect(result.map(&:path)).to eq(["docs/solutions/ui-bugs/content-missing.md"])
      expect(result.first.occurrences).to eq(2) # not inflated by the broadcast doc
    end

    it "captures issue refs and convention refs for the report" do
      docs = [solution(path: "docs/solutions/ui-bugs/content-missing.md", occurrences: 2,
                       convention: "docs/conventions/hotwire/turbo_frames.md")]

      recurrence = described_class.detect(solutions: docs, conventions: []).first

      expect(recurrence.issue_refs).to include("APP-50", "APP-60")
      expect(recurrence.convention_refs).to eq(["docs/conventions/hotwire/turbo_frames.md"])
    end
  end
end
