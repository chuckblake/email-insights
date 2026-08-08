# frozen_string_literal: true

# Tidewave MCP server for AI-assisted development.
# Opt-in: bundle config set --local with tidewave
# Then restart your Rails server.
begin
  require "tidewave"
rescue LoadError
  # Expected when tidewave is not in the bundle.
  # Enable with: bundle config set --local with tidewave
end
