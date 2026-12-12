# frozen_string_literal: true

class Journeys::Edition
  class Invalid < StandardError; end

  def self.build(report)
    events = report.events.includes(:journey_profile).order(:occurred_at, :id).to_a
    raise Invalid, "Missing emails" unless events.any?(&:email?)

    prompt = Journeys::EditionPrompt.new(report, events)
    response = Ai::Client.from_prompt(prompt).ask
    result = Ai::ResponseParser.new(required_keys: [:title, :intro, :findings], strict: true)
      .parse!(response).deep_stringify_keys
    validate(result, events.map(&:id))
  end

  def self.validate(result, ids)
    findings = result["findings"]
    raise Invalid unless findings.is_a?(Array) && findings.size.between?(1, 6)

    {
      "title" => text(result["title"], 90),
      "intro" => text(result["intro"], 240),
      "event_ids" => ids,
      "findings" => findings.map do |finding|
        raise Invalid unless finding.is_a?(Hash)
        sources = finding["sources"]
        raise Invalid unless sources.is_a?(Array) && sources.any? && (sources - ids).empty?

        { "heading" => text(finding["heading"], 90), "text" => text(finding["text"], 650), "sources" => sources.uniq }
      end
    }
  end

  def self.text(value, maximum)
    raise Invalid unless value.is_a?(String) && value.size.between?(1, maximum) && Journeys::Redactor.safe?(value)
    value
  end
end
