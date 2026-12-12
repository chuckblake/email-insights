# frozen_string_literal: true

class Journeys::Redactor
  # Aliases always include 32 unpredictable hex characters. Catch the local
  # part even if a mailer omits the domain or inserts formatting tags.
  ADDRESS = /(?:[\w.+%-]+@[\w.-]+|(?:ei-)?[a-f0-9]{32,})/i
  URL = %r{(?:https?://|www\.|mailto:)\S+}i
  SPLIT_ALIAS = /(?:ei-\s*)?(?:[a-f0-9]\s*){32}(?:@\s*[\w.-]+)?/i
  TOKEN = /[a-zA-Z0-9_+=\/-]{32,}/
  TAGS = %w[table tbody thead tfoot tr td th h1 h2 h3 h4 p div span b strong i em u blockquote ul ol li small center].freeze
  OMIT = %w[head style script noscript template form object iframe svg math audio video canvas].freeze
  COLORS = %w[color background-color].freeze
  LENGTHS = %w[font-size padding padding-top padding-bottom padding-left padding-right border-radius].freeze

  def self.clean(value)
    text = value.to_s.unicode_normalize(:nfkc).delete("\u0000").gsub(/\p{Cf}/, "")
    3.times { text = CGI.unescapeHTML(URI::DEFAULT_PARSER.unescape(text)).scrub }
    text = text.delete("\u0000").gsub(/\p{Cf}/, "").gsub(URL, "[link]").gsub(ADDRESS, "[redacted]")
    text = text.gsub(SPLIT_ALIAS, "[redacted]").gsub(TOKEN, "[redacted]")
    domain = ENV["JOURNEY_INBOUND_DOMAIN"].presence
    text = text.gsub(/#{Regexp.escape(domain)}/i, "[redacted]") if domain
    text.squish
  end

  def self.safe?(value)
    value.is_a?(String) && value == clean(value) && !value.match?(/[<>@]/)
  end

  def self.message(payload)
    html = payload["HtmlBody"].to_s
    return plain(payload["TextBody"]) if html.blank? || html.bytesize > 1_000_000

    fragment = Nokogiri::HTML5.fragment(html, max_tree_depth: 90)
    joined = fragment.text
    if joined.match?(SPLIT_ALIAS) && !joined.match?(ADDRESS)
      return plain(joined)
    end

    output = fragment.children.map { |node| render_node(node) }.join
    visible = Nokogiri::HTML5.fragment(output).text
    # A mailbox or tracking token split across elements must not survive.
    compact = visible.remove(/\s/)
    return plain(compact) if compact.match?(ADDRESS) || visible.include?("@")
    return plain(payload["TextBody"]) if visible.blank?

    [clean(visible).first(30_000), output]
  rescue ArgumentError
    plain(payload["TextBody"])
  end

  def self.plain(value)
    text = clean(value).first(30_000)
    [text, "<p>#{ERB::Util.html_escape(text)}</p>"]
  end

  def self.render_node(node)
    if node.text?
      return ERB::Util.html_escape(clean(node.text)) + " "
    end
    return "" unless node.element?
    return "" if OMIT.include?(node.name) || node.key?("hidden") || node["style"].to_s.match?(/display:\s*none/i)
    return "<br>" if node.name == "br"
    if node.name == "img"
      alt = clean(node["alt"]).first(140)
      return alt.present? ? "<div class=\"image\">#{ERB::Util.html_escape(alt)}</div> " : ""
    end

    inner = node.children.map { |child| render_node(child) }.join
    tag = TAGS.include?(node.name) ? node.name : "span"
    %(<#{tag} style="#{style(node)}">#{inner}</#{tag}> )
  end

  # Construct from a closed grammar. Never pass original attributes, style
  # sheets, tracking pixels, attachments or arbitrary CSS to the renderer.
  def self.style(node)
    rules = "color:#{node['color']};background-color:#{node['bgcolor']};text-align:#{node['align']};#{node['style']}"
    rules.downcase.split(";").filter_map do |part|
      key, value = part.split(":", 2).map(&:strip)
      next if value.blank?

      next unless (COLORS.include?(key) && value.match?(/\A(#[0-9a-f]{3,8}|[a-z]{3,16})\z/)) ||
        (LENGTHS.include?(key) && value.match?(/\A\d{1,2}px\z/)) ||
        (key == "text-align" && %w[left center right].include?(value)) ||
        (key == "font-weight" && %w[normal bold 400 500 600 700 800 900].include?(value))

      "#{key}:#{value}"
    end.join(";")
  end
end
