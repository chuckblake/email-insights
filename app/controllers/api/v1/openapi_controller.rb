# frozen_string_literal: true

# Tier-2 machine-readable contract: serves the catalog's OpenAPI 3.1 document as
# bare JSON (NOT the {ok, result} envelope) so agent frameworks can generate
# tools from it. Public.
class Api::V1::OpenapiController < Api::V1::BaseController
  skip_before_action :authenticate_api!

  def show
    render json: Api::EndpointCatalog.to_openapi
  end
end
