# frozen_string_literal: true

# Hand-authored allow-list of the agent-facing API endpoints. This is the ONE
# canonical source the discovery endpoint (tier 1), the OpenAPI document
# (tier 2), and the llms.txt file (tier 3) all read from — so the three
# discovery surfaces cannot drift apart, and the drift-guard spec can check the
# whole set against the real route table.
#
# Deliberately an allow-list, NOT route introspection: only endpoints listed
# here are advertised. Admin, settings, and web namespaces are intentionally
# absent — a new route is invisible to discovery until someone adds it here on
# purpose. CUSTOMIZE PER APP: add an Endpoint row for every agent-facing API
# endpoint you ship (the drift spec keeps the rows honest).
#
# Built from static strings only — no Account/User/Current data — so every
# discovery response is identical for every caller (enforced by the
# context-independence assertions in the drift-guard spec).
module Api
  class EndpointCatalog
    VERSION = "1.1.0"

    Endpoint = Data.define(:verb, :path, :summary, :auth, :core) do
      def core? = core
    end

    # auth values:
    #   %i[bearer] — Authorization: Bearer <api_key>
    #   %i[none]   — public, no credentials
    ENDPOINTS = [
      Endpoint.new(
        verb: "GET", path: "/api/v1", auth: %i[none], core: true,
        summary: "Discovery: unauthenticated entry point — how to authenticate, the core endpoints, and pointers to the OpenAPI spec and docs."
      ),
      Endpoint.new(
        verb: "GET", path: "/api/v1/openapi", auth: %i[none], core: false,
        summary: "OpenAPI 3.1 document for this API, generated from the endpoint catalog."
      ),
      Endpoint.new(
        verb: "GET", path: "/api/v1/me", auth: %i[bearer], core: true,
        summary: "Verify your API key: returns the authenticated user's profile and account."
      ),
      Endpoint.new(verb: "GET", path: "/api/v1/journeys", auth: %i[bearer], core: true,
        summary: "Staff only. List this account’s weekly issues and release states."),
      Endpoint.new(verb: "POST", path: "/api/v1/journeys", auth: %i[bearer], core: false,
        summary: "Staff only. Reserve a Monday with brand and week_of (YYYY-MM-DD)."),
      Endpoint.new(verb: "GET", path: "/api/v1/journeys/:id", auth: %i[bearer], core: false,
        summary: "Staff only. Review profiles, scrubbed evidence, screenshots and edition."),
      Endpoint.new(verb: "PATCH", path: "/api/v1/journeys/:id", auth: %i[bearer], core: false,
        summary: "Staff only. Reschedule week_of or correct draft edition (title, intro, findings with heading, text and sources)."),
      Endpoint.new(verb: "POST", path: "/api/v1/journeys/:id/profile", auth: %i[bearer], core: false,
        summary: "Staff only. Supply a public label. The receiving address is returned once."),
      Endpoint.new(verb: "POST", path: "/api/v1/journeys/:id/event", auth: %i[bearer], core: false,
        summary: "Staff only. Supply profile_id, kind (registration, browse, cart, click, website, gap), subject, body and ISO occurred_at."),
      Endpoint.new(verb: "POST", path: "/api/v1/journeys/:id/transition", auth: %i[bearer], core: false,
        summary: "Staff only. Set operation to generate, approve, publish, withdraw, reopen or render."),
      Endpoint.new(verb: "GET", path: "/api/v1/journeys/:id/image/:event_id", auth: %i[bearer], core: false,
        summary: "Staff only. Review a scrubbed email screenshot as JPEG.")
    ].freeze

    AUTH_VALUES = [%i[bearer], %i[none]].freeze

    class << self
      def all = ENDPOINTS

      def core = ENDPOINTS.select(&:core?)

      def version = VERSION

      # Valid OpenAPI 3.1 document built from the catalog. Un-enveloped — this is
      # the bare contract agent frameworks generate tools from.
      def to_openapi
        {
          openapi: "3.1.0",
          info: {
            title: "email_insights API",
            version: version,
            description: "A weekly customer journey report with email timelines, screenshots and source-linked findings."
          },
          servers: [{ url: "/" }],
          paths: openapi_paths,
          components: { securitySchemes: openapi_security_schemes }
        }
      end

      private

      def openapi_paths
        all.each_with_object({}) do |endpoint, paths|
          openapi_path = endpoint.path.gsub(/:(\w+)/, '{\1}')
          operation = {
            operationId: [endpoint.verb.downcase, *endpoint.path.split("/").reject { |part| part.empty? || part.start_with?(":") }].join("_"),
            responses: { "200" => { description: endpoint.path.include?("/image/") ? "Private JPEG" : "Success" } },
            summary: endpoint.summary,
            description: endpoint.summary,
            security: openapi_security_for(endpoint.auth)
          }
          body = Api::JourneyContract.body_for(endpoint)
          operation[:requestBody] = body if body
          params = openapi_path_parameters(endpoint.path)
          operation[:parameters] = params if params.any?

          (paths[openapi_path] ||= {})[endpoint.verb.downcase] = operation
        end
      end

      def openapi_path_parameters(path)
        path.scan(/:(\w+)/).flatten.map do |name|
          { name: name, in: "path", required: true, schema: { type: "string" } }
        end
      end

      def openapi_security_for(auth)
        return [] if auth == %i[none]

        [{ "bearerAuth" => [] }]
      end

      def openapi_security_schemes
        {
          bearerAuth: { type: "http", scheme: "bearer",
                        description: "API key from Settings → API Key, sent as `Authorization: Bearer <api_key>`." }
        }
      end
    end
  end
end
