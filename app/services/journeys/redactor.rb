# frozen_string_literal: true

class Journeys::Redactor
  # Aliases always include 32 unpredictable hex characters. Catch the local
  # part even if a mailer omits the domain or inserts formatting tags.
  ADDRESS = /(?:[\w.+%-]+@[\w.-]+|(?:ei-)?[a-f0-9]{32,})/i
  HEX = /[a-f0-9]{32,}/i
  URL = %r{(?:https?://|www\.|mailto:)\S+}i
  SPLIT_ALIAS = /(?:ei-\s*)?(?:[a-f0-9]\s*){32}(?:@\s*[\w.-]+)?/i
  TOKEN = /[a-zA-Z0-9_+=\/-]{32,}/
  # Readable aliases are two different Journeys::AddressWords joined by one
  # hyphen. A letter, digit, underscore or hyphen beside them makes another word.
  READABLE = /(?<![A-Za-z0-9_-])([a-z]+)-([a-z]+)(?![A-Za-z0-9_-])/i
  MARKUP = /<[^>]*>/
  # A comment, or a tag read as a browser reads it, so a quoted attribute
  # value may hold ">" (ma<b title='>'>ple). Atomic groups keep it linear.
  ELEMENT = %r{<!--(?:-?>|.*?--!?>)|<[a-z/!?](?>(?:[^>"'=]|=[[:space:]]*+(?>"[^"]*"|'[^']*'|[^[:space:]>]*))*)>}im
  # A character reference a browser reads but CGI leaves alone: HTML5 names
  # (&NewLine;) and references without their semicolon (&#45).
  REFERENCE = /&(?:#[xX]?\h+|[A-Za-z][A-Za-z0-9]{0,31});?/
  # Whitespace-separated pieces that still read as one word once formatting
  # whitespace is removed, and redaction passes before a value fails closed.
  WINDOW = 6
  ROUNDS = 6
  TAGS = %w[table tbody thead tfoot tr td th h1 h2 h3 h4 p div span b strong i em u blockquote ul ol li small center].freeze
  INLINE = %w[span b strong i em u small].freeze
  OMIT = %w[head style script noscript template form object iframe svg math audio video canvas].freeze
  COLORS = %w[color background-color].freeze
  LENGTHS = %w[font-size padding padding-top padding-bottom padding-left padding-right border-radius].freeze

  # Masks mailboxes, links and tokens, then every readable alias that a reader
  # could see once tags, encodings or formatting whitespace are taken away.
  def self.clean(value)
    text = mask(value)
    ROUNDS.times do
      return text unless identifying?(text)

      text = redact(text)
    end
    identifying?(text) ? "[redacted]" : text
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

    list = pieces(fragment.children)
    source = [" ", ""].map { |gap| reading(list, gap) { |node| node.text? ? node.text : node["alt"].to_s } }
    shown = [" ", ""].map { |gap| reading(list, gap) { |node| emitted(node) } }
    output = fragment.children.map { |node| render_node(node) }.join
    visible = Nokogiri::HTML5.fragment(output).text
    # A mailbox or tracking token split across elements or encodings must not
    # survive. A readable pair is judged on the text as a reader sees it joined,
    # before and after masking, never on the spaces the renderer adds between nodes.
    # Those checks hold only while the rendered text keeps their order: rendering
    # renames tags, and the parser can move text when it reads the result
    # (a caption rendered as a span leaves its table, so maple reads before -lantern).
    hidden = ([visible] + shown).any? { |text| hides_id?(text) } || reordered?(visible, shown[1])
    if hidden || visible.include?("@") || (source + shown).any? { |text| pairs_in(text).any? }
      return fallback(*source)
    end
    return plain(payload["TextBody"]) if visible.blank?

    [clip(mask(visible), 30_000), output]
  rescue ArgumentError
    plain(payload["TextBody"])
  end

  def self.plain(value)
    text = clip(clean(value), 30_000)
    [text, "<p>#{ERB::Util.html_escape(text)}</p>"]
  end

  # Keeps the most spaced plain reading of an email that hides every alias.
  def self.fallback(spaced, glued)
    [spaced, glued, glued.remove(/\s/)].each do |candidate|
      text, html = plain(candidate)
      return [text, html] unless exposed?(text)
    end
    plain("[redacted]")
  end

  # True when the rendered text, without whitespace, is not the checked reading.
  def self.reordered?(visible, glued)
    visible.remove(/[[:space:]]/) != glued.remove(/[[:space:]]/)
  end

  def self.exposed?(text)
    identifying?(text) || hides_id?(text)
  end

  # True when hex or a mailbox shows in a whitespace-free reading of the
  # text, with or without its tags, or when such a reading never settles.
  def self.hides_id?(text)
    [squeezed(text), *projections(text).values_at(2, 4, 6)].any? { |view| view.nil? || view.match?(ADDRESS) }
  end

  # The text without formatting whitespace, decoded until stable, so an
  # encoding that whitespace splits (%<b> 38</b>), even one that decoding
  # spaces again (% 25% 2038), is read as the reader joins it. Nil if unstable.
  def self.squeezed(text)
    settle(decode(text)) { |view| view.remove(/[[:space:]]/) }
  end

  # True when a reading of the text still holds a readable pair, would still
  # be masked once its tags are removed, or hides hex once whitespace goes.
  def self.identifying?(text)
    views = projections(text)
    return true if views.any?(&:nil?)

    _, joined, compact, tagless, bare, tree, flat = views
    [compact, bare, flat].any? { |view| view.match?(HEX) } || pairs_in(text, views).any? ||
      [joined, tagless, tree].any? { |view| mask(view) != view.squish }
  end

  # Replaces what one view shows: the text as written first, then without
  # tags, so the surrounding words keep their spacing where possible.
  def self.redact(text)
    views = projections(text)
    return "[redacted]" if views.any?(&:nil?)

    literal, joined, compact, tagless, bare, tree, flat = views
    [literal, joined, tagless, tree].uniq.each do |view|
      return strike(view) if readable_pairs(view).any? || mask(view) != view.squish

      struck = strike_windows(view) || strike_ids(view)
      return struck if struck
    end
    [compact, bare, flat].uniq.each do |view|
      struck = strike(view)
      return struck unless struck == view
    end
    strike(compact)
  end

  def self.strike(view)
    mask(view).gsub(READABLE) { |pair| readable_pairs(pair).any? ? "[redacted]" : pair }
  end

  def self.strike_windows(view)
    chunks = view.split(/[[:space:]]+/).reject(&:empty?)
    spans = window_spans(chunks)
    return if spans.empty?

    spans.reverse_each { |first, last| chunks[first..last] = strike_glue(chunks[first..last].join) }
    mask(chunks.join(" "))
  end

  # Strikes a glued span. When the pair only reads once the whitespace that
  # decoding adds is removed too (maple% 25% 202Dlantern), strikes that
  # settled form, so only the span loses its spacing.
  def self.strike_glue(glue)
    struck = strike(glue)
    return struck if [struck, struck.remove(/[[:space:]]/)].all? { |view| glued_pairs([view]).empty? }

    flat = squeezed(glue)
    flat ? strike(flat) : "[redacted]"
  end

  # Masks hex that only reads as one run once whitespace inside an encoding
  # is removed (ei-01234567% 38 9abc…), keeping the spacing around it.
  def self.strike_ids(view)
    chunks = view.split(/[[:space:]]+/).reject(&:empty?)
    spans = window_spans(chunks) { |part| glued_id?(part) }
    return if spans.empty?

    spans.reverse_each do |first, last|
      glue = squeezed(chunks[first..last].join)
      chunks[first..last] = glue ? mask(glue) : "[redacted]"
    end
    mask(chunks.join(" "))
  end

  def self.glued_id?(chunks)
    glue = squeezed(chunks.join)
    glue.nil? || glue.match?(HEX)
  end

  # Every pair in the decoded text as written, without tags, and without tags
  # and whitespace, plus pairs that only whitespace inside a word separates.
  def self.pairs_in(value, views = projections(value))
    return ["[unstable]"] if views.any?(&:nil?)

    literal, joined, _, tagless, _, tree = views
    views.uniq.flat_map { |view| readable_pairs(view) } +
      [literal, joined, tagless, tree].uniq.flat_map { |view| window_pairs(view) }
  end

  def self.readable_pairs(text)
    words = Journeys::AddressWords::SET
    text.scan(READABLE).filter_map do |pair|
      left, right = pair.map(&:downcase)
      "#{left}-#{right}" if left != right && words.include?(left) && words.include?(right)
    end
  end

  def self.window_pairs(view)
    chunks = view.split(/[[:space:]]+/).reject(&:empty?)
    window_spans(chunks).flat_map { |first, last| glued_pairs(chunks[first..last]) }
  end

  # Spans of at most WINDOW neighbouring chunks whose glued text holds a pair
  # (or what the block looks for), each narrowed to the chunks it needs. The
  # edges of a span are source whitespace, so they stay word boundaries. A span
  # without a hyphen or an encoding holds no such text, so the search jumps to
  # the next such chunk.
  def self.window_spans(chunks, &holds)
    holds ||= ->(part) { glued_pairs(part).any? }
    following = Array.new(chunks.size + 1, chunks.size)
    (chunks.size - 1).downto(0) do |index|
      following[index] = chunks[index].match?(/[-%&]/) ? index : following[index + 1]
    end
    spans = []
    first = 0
    while first < chunks.size
      last = (following[first]...[first + WINDOW, chunks.size].min).find { |index| holds.call(chunks[first..index]) }
      if last
        first += 1 while first < last && holds.call(chunks[(first + 1)..last])
        spans << [first, last]
        first = last + 1
      else
        first = [first + 1, following[first] - WINDOW + 1].max
      end
    end
    spans
  end

  # Pairs in the glued chunks, decoded until stable both as written and with
  # the whitespace that decoding adds removed again (% 25% 202D reads as -).
  def self.glued_pairs(chunks)
    glue = chunks.join
    return readable_pairs(glue) unless glue.match?(/[%&]/)

    views = [settle(glue) { |text| text }, settle(glue) { |text| text.remove(/[[:space:]]/) }]
    return ["[unstable]"] if views.any?(&:nil?)

    views.flat_map { |view| readable_pairs(view) }.uniq
  end

  # The decoded text as written, then without tags and without tags and
  # whitespace, once for each way of reading tags, the last being the HTML
  # parser's: [literal, joined, compact, tagless, bare, tree, flat]. Whitespace
  # goes before each decode, so a sequence that formatting splits
  # (maple% 2Dlantern) still decodes. Unstable views are nil.
  def self.projections(value)
    literal = decode(value)
    views = [MARKUP, ELEMENT].flat_map do |tags|
      joined = settle(literal) { |text| text.gsub(tags, "") }
      [joined, joined && settle(joined) { |text| text.gsub(tags, "").remove(/[[:space:]]/) }]
    end
    tree = tree_text(value)
    [literal, *views, tree, tree && settle(tree) { |text| text.remove(/[[:space:]]/) }]
  end

  # The text a browser shows, decoded until stable. Tree construction can move
  # text, so removing tags is not enough: stray text inside a table is placed
  # before it (<table><tr><td>-lantern</td></tr>maple</table> reads
  # maple-lantern). Nil when the parser refuses the text.
  def self.tree_text(value)
    settle(Nokogiri::HTML5.fragment(value.to_s).text) { |text| text }
  rescue ArgumentError
    nil
  end

  def self.settle(text)
    4.times do
      following = decode(yield(text))
      return following if following == text

      text = following
    end
    nil
  end

  def self.decode(value)
    text = value.to_s.unicode_normalize(:nfkc).delete("\u0000").gsub(/\p{Cf}/, "")
    3.times { text = references(CGI.unescapeHTML(URI::DEFAULT_PARSER.unescape(text).scrub)) }
    text.delete("\u0000").gsub(/\p{Cf}/, "")
  end

  # Decodes what CGI left as the HTML parser does in text, so the result
  # matches what a browser shows (maple-&NewLine;lantern, maple&#45lantern).
  def self.references(text)
    text.gsub(REFERENCE) { |reference| Nokogiri::HTML5.fragment(reference).text }
  end

  # Mailboxes, links, tokens and the inbound domain, without the pair rule.
  # Only clean and message call it; every dependant goes through them.
  def self.mask(value)
    text = decode(value).gsub(URL, "[link]").gsub(ADDRESS, "[redacted]")
    text = text.gsub(SPLIT_ALIAS, "[redacted]").gsub(TOKEN, "[redacted]")
    domain = ENV["JOURNEY_INBOUND_DOMAIN"].presence
    text = text.gsub(/#{Regexp.escape(domain)}/i, "[redacted]") if domain
    text.squish
  end

  # Cuts only at whitespace, so a shortened word such as maple-lantern-extra
  # never becomes an alias at the end of the text. Rendering puts whitespace
  # between inline nodes (.maple-lantern -extra), so words are also dropped
  # while the cut ends in a pair once whitespace is removed.
  def self.clip(text, limit)
    return text if text.length <= limit

    cut = text.first(limit)
    cut = cut.sub(/[^[:space:]]+\z/, "") unless text[limit].match?(/[[:space:]]/)
    cut = cut.rstrip
    cut = cut[0, cut.rindex(/[[:space:]]/) || 0].rstrip while trailing_pair?(cut)
    cut
  end

  # The last run of letters, digits, underscores and hyphens is a whole word,
  # so it is a bounded pair exactly when it reads as one.
  def self.trailing_pair?(text)
    view = squeezed(text)
    return text.present? unless view

    run = view.reverse[/\A[A-Za-z0-9_-]*/].reverse
    readable_pairs(run).any?
  end

  # Text nodes and image alts in rendering order. A block, line break or image
  # starts a new line; inline elements leave their text touching.
  def self.pieces(nodes, list = [])
    nodes.each do |node|
      if node.text?
        list << node
      elsif node.element? && !skipped?(node)
        block = !INLINE.include?(node.name) && (TAGS.include?(node.name) || %w[br img].include?(node.name))
        list << :break if block
        if node.name == "img"
          list << node
        else
          pieces(node.children, list)
        end
        list << :break if block
      end
    end
    list
  end

  def self.reading(list, gap)
    list.map { |piece| piece.equal?(:break) ? gap : yield(piece) }.join
  end

  # What the renderer shows for a text node or an image.
  def self.emitted(node)
    node.text? ? mask(node.text) : clip(mask(node["alt"]), 140)
  end

  def self.skipped?(node)
    OMIT.include?(node.name) || node.key?("hidden") || node["style"].to_s.match?(/display:\s*none/i)
  end

  def self.render_node(node)
    if node.text?
      return ERB::Util.html_escape(emitted(node)) + " "
    end
    return "" if !node.element? || skipped?(node)
    return "<br>" if node.name == "br"
    if node.name == "img"
      alt = emitted(node)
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
