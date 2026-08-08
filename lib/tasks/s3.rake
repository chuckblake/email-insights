# frozen_string_literal: true

namespace :s3 do
  namespace :r2 do
    desc "Create R2 buckets for the current environment"
    task create_buckets: :environment do
      app_name = Rails.application.class.module_parent_name.underscore
      env = Rails.env

      buckets = ["#{app_name}-#{env}", "#{app_name}-#{env}-public"]

      buckets.each do |bucket|
        puts "Creating bucket: #{bucket}"
        # Uses AWS SDK configured via credentials
        client = Aws::S3::Client.new(
          access_key_id: Rails.application.credentials.dig(:cloudflare, :r2_access_key_id),
          secret_access_key: Rails.application.credentials.dig(:cloudflare, :r2_secret_access_key),
          endpoint: Rails.application.credentials.dig(:cloudflare, :r2_endpoint),
          region: "auto"
        )

        begin
          client.create_bucket(bucket: bucket)
          puts "  Created: #{bucket}"
        rescue Aws::S3::Errors::BucketAlreadyOwnedByYou
          puts "  Already exists: #{bucket}"
        end
      end
    end

    desc "Configure CORS for R2 buckets"
    task configure_cors: :environment do
      app_name = Rails.application.class.module_parent_name.underscore
      env = Rails.env
      bucket = "#{app_name}-#{env}"

      client = Aws::S3::Client.new(
        access_key_id: Rails.application.credentials.dig(:cloudflare, :r2_access_key_id),
        secret_access_key: Rails.application.credentials.dig(:cloudflare, :r2_secret_access_key),
        endpoint: Rails.application.credentials.dig(:cloudflare, :r2_endpoint),
        region: "auto"
      )

      cors_config = {
        cors_configuration: {
          cors_rules: [
            {
              allowed_headers: ["*"],
              allowed_methods: ["GET", "PUT", "POST"],
              allowed_origins: ["*"],
              max_age_seconds: 3600
            }
          ]
        }
      }

      client.put_bucket_cors(bucket: bucket, **cors_config)
      puts "CORS configured for #{bucket}"
    end

    desc "Full R2 setup (buckets + CORS)"
    task setup: [:create_buckets, :configure_cors]

    desc "List all R2 buckets"
    task list: :environment do
      client = Aws::S3::Client.new(
        access_key_id: Rails.application.credentials.dig(:cloudflare, :r2_access_key_id),
        secret_access_key: Rails.application.credentials.dig(:cloudflare, :r2_secret_access_key),
        endpoint: Rails.application.credentials.dig(:cloudflare, :r2_endpoint),
        region: "auto"
      )

      resp = client.list_buckets
      resp.buckets.each { |b| puts "  #{b.name} (created: #{b.creation_date})" }
    end
  end
end
