# frozen_string_literal: true

# One step in the new-account onboarding spine. Completion is a lambda evaluated
# against an Account, so a step's "done" state is always computed from real data
# and can never be faked or drift out of sync with reality.
#
# `route` is a symbol naming a global path helper (e.g. :work_queues_path) and
# `support_anchor` is the id of a section on /support (e.g. "work-queues"). The
# onboarding integrity spec asserts both resolve, so a step that points at a
# renamed route or a missing support section fails the build.
class Onboarding::Step
  attr_reader :key, :title, :description, :cta_label, :route, :support_anchor, :warning

  def initialize(key:, title:, description:, cta_label:, route:, support_anchor:, completion:, warning: nil)
    @key = key
    @title = title
    @description = description
    @cta_label = cta_label
    @route = route
    @support_anchor = support_anchor
    @completion = completion
    @warning = warning
  end

  def complete?(account)
    @completion.call(account)
  end
end
