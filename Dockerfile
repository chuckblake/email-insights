FROM ruby:3.3.14-slim-bookworm AS base
WORKDIR /rails
ENV RAILS_ENV=production BUNDLE_DEPLOYMENT=1 BUNDLE_PATH=/usr/local/bundle \
    BUNDLE_WITHOUT=development:test BROWSER_PATH=/usr/bin/chromium
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates chromium chromium-sandbox fonts-liberation libpq5 libvips42 tini tzdata \
    && rm -rf /var/lib/apt/lists/*

FROM base AS build
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential git libpq-dev libyaml-dev pkg-config && rm -rf /var/lib/apt/lists/* \
    && gem install bundler -v 4.0.8 --no-document
COPY Gemfile Gemfile.lock ./
RUN bundle install && rm -rf /usr/local/bundle/cache
COPY . .
RUN SECRET_KEY_BASE_DUMMY=1 AWS_EC2_METADATA_DISABLED=true bin/rails assets:precompile

FROM base
COPY --from=build /usr/local/bundle /usr/local/bundle
COPY --from=build /rails /rails
RUN groupadd --gid 1000 rails && useradd --create-home --uid 1000 --gid 1000 rails \
    && mkdir -p log storage tmp/pids && chown -R rails:rails log storage tmp
USER rails
ENTRYPOINT ["/usr/bin/tini", "--"]
CMD ["bin/rails", "server", "-b", "0.0.0.0"]
