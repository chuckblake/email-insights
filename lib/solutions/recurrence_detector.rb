# frozen_string_literal: true

module Solutions
  # Detects when a documented bug class in docs/solutions/ has *recurred*, and flags it for
  # promotion into an authoritative docs/conventions/ rule. It is the "missing middle"
  # of the compound-learning loop: capture (ce-compound) → recall (ce-learnings-researcher) →
  # **promotion + guard** (here) → enforcement (a convention rule + an automated check).
  #
  # Pure and Rails-free, mirroring lib/solutions/frontmatter_linter.rb: `detect` takes already-parsed
  # docs (path + title + body) and returns Recurrence values. All I/O — globbing, frontmatter
  # splitting, printing, exit codes — lives in bin/detect-recurrence, so this module is unit-testable
  # from synthetic strings alone.
  #
  # ── Clustering key (the load-bearing decision; see  plan +  learning) ──
  # The issue's framing ("shared module/component/symptom → recurrence count") does not survive the
  # real corpus: the two known "Content missing" incidents (see docs/solutions/README.md) live in ONE doc (the
  # second folded into an "## Also seen on" section), and `module` splits related docs
  # (turbo-frame doc is module:admin; the broadcast doc is module:hotwire). So v1 keys recurrence on
  # WITHIN-DOC incident counting:
  #
  #   occurrences = 1 (primary incident) + number of "## Also seen on" sections in the body.
  #
  # A class is FLAGGED for promotion when it recurred (occurrences >= 2) AND no convention it
  # references links *back* to it (a missing bidirectional link = not yet promoted). When the
  # convention links back, the class is "promoted" and drops off the flag list — so this very PR's
  # turbo_frames.md down-link visibly closes the loop for the worked example.
  #
  # DELIBERATE LIMITATION (printed by bin/detect-recurrence, never silently swallowed): cross-doc
  # recurrences — the same class spread across SEPARATE docs (e.g. the broadcast-render-path class,
  # docs dated 05-07/05-14/05-27) — are NOT detected here. Reliable cross-doc class identity needs an
  # *authored* key (the  lesson: do not infer identity from fuzzy metadata). Inferring it from
  # shared component/tags would re-introduce exactly the over-clustering false positives  warns
  # against — the turbo-frame and broadcast docs share both component:hotwire_turbo and the generic
  # `hotwire` tag yet are different classes. A future version may add an explicit `bug_class:` token;
  # until then v1 reports the high-confidence within-doc signal and names what it does not cover.
  module RecurrenceDetector
    # One recurred bug class. `promoted` is true when a referenced convention links back to the doc.
    Recurrence = Data.define(:title, :path, :occurrences, :issue_refs, :convention_refs, :promoted) do
      def promoted? = promoted
      # Recurred AND not yet promoted → needs an authoritative convention rule.
      def flagged? = occurrences >= 2 && !promoted
    end

    ALSO_SEEN_ON_RE = /^\#{2,6}\s+Also seen on/i
    CONVENTION_REF_RE = %r{docs/conventions/[\w./-]+\.md}
    ISSUE_REF_RE = /[A-Z]{2,}-\d+/

    # @param solutions [Array<Hash>] each { path:, title:, body: } — body is the markdown after frontmatter
    # @param conventions [Array<Hash>] each { path:, body: } — used to detect the convention→solution back-link
    # @return [Array<Recurrence>] only docs that recurred (occurrences >= 2)
    def self.detect(solutions:, conventions:)
      solutions.filter_map do |doc|
        occurrences = occurrence_count(doc[:body])
        next if occurrences < 2

        refs = convention_refs(doc[:body])
        Recurrence.new(
          title: doc[:title],
          path: doc[:path],
          occurrences:,
          issue_refs: issue_refs(doc[:body]),
          convention_refs: refs,
          promoted: refs.any? { |ref| convention_links_back?(conventions, ref, doc[:path]) }
        )
      end
    end

    # 1 primary incident + one per "## Also seen on" section.
    def self.occurrence_count(body)
      1 + body.to_s.scan(ALSO_SEEN_ON_RE).size
    end

    def self.convention_refs(body)
      body.to_s.scan(CONVENTION_REF_RE).uniq.sort
    end

    def self.issue_refs(body)
      body.to_s.scan(ISSUE_REF_RE).uniq.sort
    end

    # A class is promoted when the convention it points to points back at it — match conventions by
    # basename (robust to relative-path forms) and look for the solution's basename in their body.
    def self.convention_links_back?(conventions, convention_ref, solution_path)
      target = File.basename(convention_ref)
      solution_base = File.basename(solution_path)
      conventions.any? do |convention|
        File.basename(convention[:path].to_s) == target && convention[:body].to_s.include?(solution_base)
      end
    end

    private_class_method :occurrence_count, :convention_refs, :issue_refs, :convention_links_back?
  end
end
