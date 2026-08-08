# frozen_string_literal: true

# Tier-3 discovery: GET /llms.txt, the llmstxt.org convention. A small
# plain-text file pointing an LLM/agent at the discovery endpoint, the OpenAPI
# spec, and the in-app manual. Links are built from the same route helpers the
# other surfaces use, so they cannot drift. Unauthenticated.
class LlmsController < ApplicationController
  allow_unauthenticated_access

  def show
    render plain: llms_body, content_type: "text/plain"
  end

  private

  def llms_body
    <<~TXT
      # email_insights

      > Agent-assisted competitive email intelligence that turns permissioned evidence into one human-approved lifecycle experiment each week.

      ## API

      - [Start here (discovery)](#{api_v1_root_url}): unauthenticated entry point — how to
        authenticate and the core endpoints.
      - [OpenAPI spec](#{api_v1_openapi_url}): machine-readable contract (OpenAPI 3.1).
      - [Support manual](#{support_url}): the in-app documentation.
    TXT
  end
end
