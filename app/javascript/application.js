// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import "@hotwired/turbo-rails"
import "controllers"
import "custom_turbo_stream_actions"
import "railspress"

// ActiveStorage for direct uploads to S3
import * as ActiveStorage from "@rails/activestorage"
ActiveStorage.start()
