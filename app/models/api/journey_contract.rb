# frozen_string_literal: true

module Api
  class JourneyContract
    TEXT = { type: "string" }.freeze
    DAY = { type: "string", format: "date", description: "Monday in America/New_York" }.freeze
    EDITION = {
      type: "object", required: %w[title intro findings],
      properties: {
        title: TEXT, intro: TEXT, findings: {
          type: "array", minItems: 1, maxItems: 6,
          items: {
            type: "object", required: %w[heading text sources],
            properties: { heading: TEXT, text: TEXT, sources: { type: "array", minItems: 1, items: { type: "integer" } } }
          }
        }
      }
    }.freeze

    def self.body_for(endpoint)
      schema = case [endpoint.verb, endpoint.path]
      when ["POST", "/api/v1/journeys"]
        { required: %w[brand week_of], properties: { brand: TEXT, week_of: DAY } }
      when ["PATCH", "/api/v1/journeys/:id"]
        { minProperties: 1, properties: { week_of: DAY, edition: EDITION } }
      when ["POST", "/api/v1/journeys/:id/profile"]
        { required: ["label"], properties: { label: TEXT } }
      when ["POST", "/api/v1/journeys/:id/event"]
        { required: %w[profile_id kind subject occurred_at], properties: {
          profile_id: { type: "integer" }, kind: TEXT.merge(enum: %w[registration browse cart click website gap]),
          subject: TEXT, body: TEXT, occurred_at: TEXT.merge(format: "date-time")
        } }
      when ["POST", "/api/v1/journeys/:id/transition"]
        { required: ["operation"], properties: { operation: TEXT.merge(enum: %w[generate approve publish withdraw reopen render]) } }
      else
        return
      end
      { required: true, content: { "application/json" => { schema: schema.merge(type: "object") } } }
    end
  end
end
