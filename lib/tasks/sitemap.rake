# frozen_string_literal: true

# Generate sitemap.xml
# Usage: rails sitemap:generate
# Configure SITEMAP_HOST env var for production domain.
namespace :sitemap do
  desc "Generate sitemap.xml"
  task generate: :environment do
    host = ENV.fetch("SITEMAP_HOST", "https://emailinsights.com")

    urls = []
    urls << { loc: host, changefreq: "daily", priority: "1.0" }
    urls << { loc: "#{host}/site/privacy", changefreq: "monthly", priority: "0.3" }
    urls << { loc: "#{host}/site/terms", changefreq: "monthly", priority: "0.3" }

    # Add your app-specific URLs here:
    # YourModel.find_each do |record|
    #   urls << { loc: "#{host}/path/#{record.slug}", changefreq: "weekly", priority: "0.7" }
    # end

    builder = Nokogiri::XML::Builder.new(encoding: "UTF-8") do |xml|
      xml.urlset(xmlns: "http://www.sitemaps.org/schemas/sitemap/0.9") do
        urls.each do |url|
          xml.url do
            xml.loc url[:loc]
            xml.changefreq url[:changefreq] if url[:changefreq]
            xml.priority url[:priority] if url[:priority]
          end
        end
      end
    end

    path = Rails.root.join("public", "sitemap.xml")
    File.write(path, builder.to_xml)
    puts "Sitemap written to #{path} (#{urls.size} URLs)"
  end
end
