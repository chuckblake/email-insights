# Self-contained, clearly labeled fictional issue. No seeded user, keys or inbox required.
class Journeys::Example
  Profile = Data.define(:label)
  Event = Data.define(:id, :journey_profile, :kind, :subject, :body, :occurred_at, :art) do
    def email? = kind == "email"
  end

  def brand = "Summit Supply"
  def slug = "summit-supply"
  def example? = true
  def profiles = @profiles ||= ["Subscriber", "Product browser", "Cart abandoner", "Engaged reader"].map { Profile.new(_1) }

  def edition
    {
      "title" => "Four paths through Summit Supply’s first week",
      "intro" => "We followed four shoppers from signup through day seven. Each started with the same welcome offer. Their inboxes soon looked different.",
      "findings" => [
        { "heading" => "The same offer reached all four inboxes",
          "text" => "Each profile received a 15% welcome offer within minutes of signup. The first message described the discount as a first-order offer.",
          "sources" => [5, 6, 7, 8] },
        { "heading" => "One cart, two reminders",
          "text" => "Four hours after the cart profile added the Trail Pack, its first reminder arrived. Another followed the next morning. Both named the pack. Neither included a new discount.",
          "sources" => [11, 12, 14] },
        { "heading" => "A shipping condition surfaced at checkout",
          "text" => "The engaged reader’s email said “Free shipping.” The linked page captured five minutes later showed a $75 minimum.",
          "sources" => [17, 18] }
      ]
    }
  end

  def timeline
    @timeline ||= begin
      start = Time.find_zone!(JourneyReport::ZONE).local(2026, 11, 2, 9)
      rows = []
      add = lambda do |profile, minutes, kind, subject, body = "", art = nil|
        rows << Event.new(rows.size + 1, profiles[profile], kind, subject, body, start + minutes.minutes, art)
      end
      4.times { |i| add.call(i, i, "registration", "Newsletter signup confirmed") }
      4.times { |i| add.call(i, 4 + i, "email", "Welcome to the trail", "Take 15% off your first order.", "welcome") }
      add.call(1, 85, "browse", "Viewed the Trail Pack")
      add.call(3, 105, "click", "Opened the welcome offer")
      add.call(2, 300, "cart", "Added one Trail Pack to the cart")
      add.call(2, 540, "email", "Still thinking it over?", "Your Trail Pack is waiting in your cart.", "pack")
      add.call(1, 660, "email", "A closer look at the Trail Pack", "See what fits in the 24-liter pack.", "pack")
      add.call(2, 1520, "email", "Your cart is still here", "Return to your Trail Pack.", "pack")
      add.call(0, 2900, "email", "The weekend trail guide", "Three easy routes for a Saturday hike.", "welcome")
      add.call(1, 2902, "email", "The weekend trail guide", "Three easy routes for a Saturday hike.", "welcome")
      add.call(3, 4320, "email", "Free shipping", "Pack for the weekend. Free shipping.", "offer")
      add.call(3, 4325, "website", "Captured offer page", "Free shipping on orders over $75.")
      add.call(2, 5840, "email", "The weekend trail guide", "Three easy routes for a Saturday hike.", "welcome")
      add.call(3, 7260, "email", "The last stretch", "15% off your first order ends tomorrow.", "offer")
      add.call(0, 8700, "email", "Last day for 15% off", "Your welcome offer ends tonight.", "offer")
      add.call(3, 8710, "email", "Last day for 15% off", "Your welcome offer ends tonight.", "offer")
      rows
    end
  end
end
