# frozen_string_literal: true

require "rails_helper"

# The contract test for the agent discovery surface. A wrong/stale discovery
# document is worse than none — agents verify against live responses and act on
# confident misunderstanding. These assertions fail CI the moment the advertised
# surface diverges from the real routes, the version constant, or its own
# pointers, or if any tenant-specific data leaks into a public response.
RSpec.describe "Agent discovery drift guard", type: :request do
  # All real routes as a Set of [verb, normalized_path], e.g. ["GET", "/api/v1/me"].
  let(:real_routes) do
    Rails.application.routes.routes.filter_map do |route|
      verb = route.verb.to_s
      next if verb.blank?

      path = route.path.spec.to_s.sub(/\(\.:format\)\z/, "")
      [verb, path]
    end.to_set
  end

  describe "every advertised endpoint resolves to a real route (advertised ⊆ real)" do
    it "matches each catalog entry's verb + path against the route table" do
      Api::EndpointCatalog.all.each do |endpoint|
        expect(real_routes).to include([endpoint.verb, endpoint.path]),
          "catalog advertises #{endpoint.verb} #{endpoint.path} but no such route exists"
      end
    end
  end

  describe "catalog is a deliberate allow-list" do
    it "excludes admin/settings/dev/webhook namespaces" do
      paths = Api::EndpointCatalog.all.map(&:path)
      expect(paths.join("\n")).not_to match(/admin|settings|dev|webhook/)
      expect(paths).to all(start_with("/api/v1"))
    end
  end

  describe "version single-sourcing" do
    it "advertises the catalog's version constant" do
      get "/api/v1"
      expect(response.parsed_body["version"]).to eq(Api::EndpointCatalog::VERSION)
    end
  end

  describe "pointers resolve (no dangling links)" do
    it "tier-1 points at the real support, openapi, and llms routes" do
      get "/api/v1"
      docs = response.parsed_body["docs"]
      [docs["support"], docs["openapi"], docs["llms_txt"]].each do |url|
        path = URI.parse(url).path
        expect { Rails.application.routes.recognize_path(path) }.not_to raise_error,
          "discovery points at #{path}, which does not route"
      end
    end
  end

  describe "OpenAPI covers the catalog" do
    it "has a path item for every catalog path (paths ⊇ catalog)" do
      get "/api/v1/openapi"
      openapi_paths = response.parsed_body["paths"].keys
      catalog_openapi_paths = Api::EndpointCatalog.all.map { |e| e.path.gsub(/:(\w+)/, '{\1}') }.uniq
      expect(openapi_paths).to include(*catalog_openapi_paths)
    end
  end

  describe "context-independence (no tenant data leaks into public surfaces)" do
    fixtures :accounts, :users

    let(:api_key) { users(:regular_user).generate_api_key! }
    let(:auth_headers) { { "Authorization" => "Bearer #{api_key}" } }

    %w[/api/v1 /.well-known/agent.json /api/v1/openapi /llms.txt].each do |path|
      it "returns an identical response for #{path} with and without credentials" do
        get path
        anonymous = response.body

        get path, headers: auth_headers
        authenticated = response.body

        expect(authenticated).to eq(anonymous)
      end
    end
  end
end
