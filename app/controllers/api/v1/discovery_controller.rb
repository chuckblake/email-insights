# frozen_string_literal: true

# Tier-1 agent discovery: an unauthenticated "start here" document an agent can
# fetch knowing nothing but the base URL. Served from GET /api/v1 and from
# GET /.well-known/agent.json. Returns a tiny flat JSON (not the {ok, result}
# envelope) — product one-liner, how to authenticate, the core workflow
# endpoints, and pointers to the OpenAPI spec and llms.txt.
class Api::V1::DiscoveryController < Api::V1::BaseController
  skip_before_action :authenticate_api!

  def show
    render json: {
      product: "email_insights — Agent-assisted competitive email intelligence that turns permissioned evidence into one human-approved lifecycle experiment each week.",
      version: Api::EndpointCatalog.version,
      authentication: {
        scheme: "Bearer",
        how_to_get_a_key: "Sign in to email_insights and visit Settings → API Key.",
        headers: {
          "Authorization" => "Bearer <api_key>"
        }
      },
      start_here: Api::EndpointCatalog.core.map do |endpoint|
        { method: endpoint.verb, path: endpoint.path, summary: endpoint.summary }
      end,
      docs: {
        support: support_url,
        openapi: api_v1_openapi_url,
        llms_txt: llms_url
      }
    }
  end
end
