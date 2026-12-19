source "https://rubygems.org"

# Framework
gem "rails", github: "rails/rails", branch: "main"
gem "propshaft"                        # Modern asset pipeline (no Webpack)
gem "puma"                             # Web server
gem "importmap-rails"                  # ESM import maps (no bundler)
gem "turbo-rails"                      # Hotwire Turbo
gem "stimulus-rails"                   # Hotwire Stimulus
gem "tailwindcss-rails"                # Tailwind CSS
gem "jbuilder"                         # JSON APIs
gem "bcrypt"                           # has_secure_password

# PostgreSQL
gem "pg"                               # PostgreSQL

# Rails 8 Solid adapters
gem "solid_cable"
gem "solid_cache"
gem "solid_queue"

# Infrastructure
gem "bootsnap", require: false         # Faster boot
gem "thruster", require: false         # HTTP caching/compression for Puma
gem "openssl"                          # SSL configuration
gem "ostruct"                          # Ruby 4.0 removed from stdlib
gem "tzinfo-data", platforms: %i[windows jruby]

# Background jobs dashboard
gem "mission_control-jobs"             # SolidQueue web UI (mounted at /jobs under AdminConstraint)

# HTTP client
gem "faraday"
gem "faraday-follow_redirects"

# Pagination
gem "kaminari"

# Markdown rendering
gem "kramdown"
gem "kramdown-parser-gfm"
gem "rouge"

# JSON schema validation
gem "json-schema"

# AI / LLM
gem "ruby_llm", "~> 2.2.3"
gem "anthropic"
gem "neighbor"                         # pgvector for embeddings
gem "prompt_engine", git: "https://github.com/c-sonnier/prompt_engine.git", ref: "2bc9ec01b148853232faa29ede6a5f9ed94940d1" # SHA-pinned fork (supply-chain hardening) - bump deliberately

# OAuth authentication
gem "omniauth", "~> 2.4"
gem "omniauth-rails_csrf_protection"
gem "omniauth-linkedin-openid"
gem "omniauth-google-oauth2", "~> 1.2"

# Active Storage
gem "image_processing"                 # uses vips — ensure libvips installed in all environments
gem "ferrum", "~> 1.0.0", require: false
gem "aws-sdk-s3", require: false       # S3-compatible (Cloudflare R2)

# Error tracking & monitoring
gem "sentry-ruby"
gem "sentry-rails"
gem "stackprof"

# Analytics
gem "posthog-ruby"

# Payments
gem "stripe"

# CMS / Blog
gem "railspress-engine", github: "aviflombaum/railspress-engine", ref: "c9460628dd7fece554887f93d137950cc654b7ba" # SHA-pinned fork (supply-chain hardening) - bump deliberately

# Email
gem "premailer-rails"                  # CSS inlining for mailer templates

# View tooling
gem "action_version_preview", github: "aviflombaum/action_version_preview", ref: "12d2743e7ab144eb76eaefa64fe4e0716ea53186" # SHA-pinned fork (supply-chain hardening) - bump deliberately

group :development, :test do
  gem "debug", require: "debug/prelude", platforms: %i[mri windows]
  gem "pry-rails"
  gem "rspec-rails"
  gem "parallel_tests"                   # Parallel test execution
end

group :test do
  gem "cuprite"
  gem "simplecov", require: false
  gem "test-prof"
  gem "vcr"
  gem "webmock"
end

group :development do
  gem "annotaterb"
  gem "bundler-audit", require: false
  gem "brakeman", require: false
  gem "erb_lint"
  gem "hotwire-spark"
  gem "letter_opener"
  gem "overmind"
  gem "rubocop-rails-omakase", require: false
  gem "ruby-lsp", require: false
  gem "ruby-lsp-rspec", require: false
  gem "tidewave"
  gem "web-console"
end

# Tidewave MCP - opt-in only (breaks Procfile.dev on Coder instances)
# Enable: bundle config set --local with tidewave && bundle install
# Disable: bundle config unset with && bundle install
group :tidewave do
end
