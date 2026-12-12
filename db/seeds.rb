# frozen_string_literal: true

# Load ruby_llm model registry into database
if defined?(Model) && Model.table_exists? && Model.count.zero?
  puts "Loading ruby_llm model registry..."
  RubyLLM.models.load_from_json!
  Model.save_to_database
  puts "Loaded #{Model.count} models into database"
end

# Default admin account — development and test only.
#
# The credentials below are publicly documented (README, docs/app_generator.md),
# so they must never exist in production. bin/production runs db:seed on every
# deploy. Production skips the sample account, messages and CMS content.
if Rails.env.local?
  account = Account.find_or_create_by!(name: "Admin") do |a|
    puts "Creating admin account..."
  end

  user = User.find_or_create_by!(email_address: "admin@example.com") do |u|
    u.account = account
    u.first_name = "Admin"
    u.last_name = "User"
    u.password = "password"
    u.password_confirmation = "password"
    u.role = :admin
    u.staff = true
    u.confirmed_at = Time.current
    puts "Creating admin user (admin@example.com / password, staff)..."
  end
  user.accept_consent(:registration) unless user.registration_consents_accepted?
else
  puts "Seeds: no admin user seeded in #{Rails.env} (dev/test-only default admin). " \
       "Create a real admin via the console, e.g. " \
       "User.create_with_account(email_address: ..., password: ..., role: :admin, staff: true). " \
       "`staff: true` is what grants admin panel access."
end

return unless Rails.env.local?

# AppDemo seed data
if defined?(AppDemo::Message)
  demo_messages = [
    { content: "Welcome to the app demo!", author: "System", status: "active" },
    { content: "Try opening this in two tabs.", author: "System", status: "active" },
    { content: "Messages broadcast in real-time.", author: "System", status: "active" },
    { content: "User onboarding flow completed successfully.", author: "Admin User", status: "active" },
    { content: "Waiting for external API response.", author: "Background Worker", status: "pending" },
    { content: "Payment webhook pending verification.", author: "Stripe Integration", status: "pending" },
    { content: "Email delivery queued for processing.", author: "Mailer Service", status: "pending" },
    { content: "Failed to connect to upstream service.", author: "Health Check", status: "failed" },
    { content: "Rate limit exceeded for API endpoint.", author: "API Gateway", status: "failed" },
    { content: "Previous terms of service document.", author: "Legal Team", status: "archived" },
    { content: "Deprecated v1 API migration notes.", author: "Engineering", status: "archived" },
    { content: "Q3 performance report generated.", author: "Analytics", status: "active" },
    { content: "Database backup completed at 03:00 UTC.", author: "Cron Scheduler", status: "archived" },
    { content: "New feature flag enabled for beta users.", author: "Product Team", status: "pending" },
    { content: "SSL certificate renewal failed.", author: "DevOps Monitor", status: "failed" }
  ]

  demo_messages.each do |attrs|
    AppDemo::Message.find_or_create_by!(content: attrs[:content]) do |msg|
      msg.author = attrs[:author]
      msg.status = attrs[:status]
    end
  end
  puts "  AppDemo seed data created (#{AppDemo::Message.count} messages)"
end

# Railspress blog demo content
if defined?(Railspress::Post) && Railspress::Post.table_exists?
  admin = User.find_by(email_address: "admin@example.com")

  # Categories
  engineering = Railspress::Category.find_or_create_by!(slug: "engineering") do |c|
    c.name = "Engineering"
    c.description = "Technical posts about building and shipping software."
  end

  product = Railspress::Category.find_or_create_by!(slug: "product") do |c|
    c.name = "Product"
    c.description = "Product updates, launches, and roadmap."
  end

  # Tags
  tags = %w[rails ruby hotwire turbo stimulus deployment].map do |name|
    Railspress::Tag.find_or_create_by!(slug: name) { |t| t.name = name.capitalize }
  end

  # Posts
  posts_data = [
    {
      slug: "welcome-to-the-blog",
      title: "Welcome to the Blog",
      category: product,
      tags: [tags[0], tags[1]],
      content: <<~HTML
        <h2>Hello World</h2>
        <p>This is the first post on the blog, created automatically by the seed data. It demonstrates how Railspress integrates with your Rails application.</p>
        <p>Railspress provides a full blog engine with categories, tags, rich text content via ActionText, and image variants via ActiveStorage.</p>
        <h3>Key Features</h3>
        <ul>
          <li>Rich text editing with Lexxy editor</li>
          <li>Categories and tags for organization</li>
          <li>SEO-friendly slugs and meta fields</li>
          <li>Image variants for responsive images</li>
          <li>Reading time estimation</li>
        </ul>
        <p>Head to <code>/railspress</code> to manage posts from the admin panel.</p>
      HTML
    },
    {
      slug: "building-with-hotwire",
      title: "Building Modern UIs with Hotwire",
      category: engineering,
      tags: [tags[2], tags[3], tags[4]],
      content: <<~HTML
        <h2>Hotwire: HTML Over The Wire</h2>
        <p>Hotwire is the default front-end framework for Rails. It combines Turbo and Stimulus to deliver fast, modern user interfaces without writing much JavaScript.</p>
        <h3>Turbo Drive</h3>
        <p>Turbo Drive intercepts link clicks and form submissions, replacing full page loads with fetch requests. The result feels like a single-page application without the complexity.</p>
        <h3>Turbo Frames</h3>
        <p>Turbo Frames decompose pages into independent contexts that can be lazily loaded and updated. Perfect for modals, inline editing, and partial page updates.</p>
        <h3>Turbo Streams</h3>
        <p>Turbo Streams deliver page changes as a set of CRUD-like actions over WebSocket or in response to form submissions. Ideal for real-time updates.</p>
        <p>Check out the <strong>Streams</strong> demo in the AppDemo section to see this in action.</p>
      HTML
    },
    {
      slug: "deployment-patterns",
      title: "Rails Deployment with Kamal and Docker",
      category: engineering,
      tags: [tags[0], tags[5]],
      content: <<~HTML
        <h2>Modern Rails Deployment</h2>
        <p>This app is configured for deployment with Kamal, the deployment tool from 37signals. Kamal uses Docker containers deployed directly to your servers via SSH.</p>
        <h3>Why Kamal?</h3>
        <ul>
          <li>Zero-downtime deploys with rolling restarts</li>
          <li>Docker-based — consistent environments everywhere</li>
          <li>Simple configuration via <code>config/deploy.yml</code></li>
          <li>Built-in SSL via Let's Encrypt</li>
          <li>No Kubernetes required</li>
        </ul>
        <p>See <code>docs/deploy.md</code> for the full deployment guide.</p>
      HTML
    }
  ]

  posts_data.each do |data|
    post = Railspress::Post.find_or_create_by!(slug: data[:slug]) do |p|
      p.title = data[:title]
      p.category = data[:category]
      p.author_id = admin&.id
      p.status = :published
      p.published_at = Time.current - rand(1..30).days
      p.content = data[:content]
    end

    # Associate tags
    data[:tags].each do |tag|
      unless post.tags.include?(tag)
        post.tags << tag
      end
    end
  end

  puts "  Railspress blog seeded (#{Railspress::Post.count} posts, #{Railspress::Category.count} categories, #{Railspress::Tag.count} tags)"
end

# App Demo AI seeds — only run when AI system is available
if defined?(AppDemo::AiResponse) && defined?(Chat)
  Rails.logger.info "Seeding AppDemo AI data..."

  # The PromptEngine prompt is loaded via `bin/rails prompts:import`
  # (runs automatically during app generation)
  Rails.logger.info "  PromptEngine prompts loaded via prompts:import"
end
