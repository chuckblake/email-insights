# frozen_string_literal: true

class Journeys::Inbound
  def self.call(payload)
    return :bad_request unless payload.is_a?(Hash) && payload["MessageID"].is_a?(String) && payload["MessageID"].present?

    recipients = payload["ToFull"]
    recipient = payload["OriginalRecipient"].presence
    recipient ||= recipients.first["Email"] if recipients.is_a?(Array) && recipients.one? && recipients.first.is_a?(Hash)
    return :bad_request unless recipient.is_a?(String)
    profile = JourneyProfile.find_by(address_digest: JourneyProfile.digest(recipient))
    return :ok unless profile && !profile.journey_report.withdrawn?

    key = Digest::SHA256.hexdigest("#{profile.id}:#{payload.fetch('MessageID')}")
    return :ok if profile.events.exists?(delivery_digest: key)

    body, html = Journeys::Redactor.message(payload)
    profile.events.create_or_find_by!(delivery_digest: key) do |event|
      event.kind = :email
      event.occurred_at = Time.current
      event.subject = Journeys::Redactor.clip(Journeys::Redactor.clean(payload["Subject"]), 250).presence || "Untitled email"
      event.body = body
      event.clean_html = html
    end
    :ok
  end
end
