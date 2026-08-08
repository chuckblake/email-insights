# frozen_string_literal: true

module BackgroundBroadcastable
  extend ActiveSupport::Concern

  included do
    include ActionView::RecordIdentifier
  end

  def broadcast_replace(stream, target:, partial:, locals: {})
    Turbo::StreamsChannel.broadcast_replace_to(stream, target: target, partial: partial, locals: locals)
  end

  def broadcast_append(stream, target:, partial:, locals: {})
    Turbo::StreamsChannel.broadcast_append_to(stream, target: target, partial: partial, locals: locals)
  end

  def broadcast_remove(stream, target:)
    Turbo::StreamsChannel.broadcast_remove_to(stream, target: target)
  end

  def broadcast_redirect(stream, url)
    Turbo::StreamsChannel.broadcast_action_to(stream, action: "redirect_to", attributes: { url: url })
  end

  def broadcast_flash(stream, type, message)
    Turbo::StreamsChannel.broadcast_append_to(
      stream,
      target: "flash_messages",
      partial: "admin/shared/flash_message",
      locals: { type: type.to_s, message: message }
    )
  end

  def broadcast_log(stream, message)
    Turbo::StreamsChannel.broadcast_action_to(stream, action: "console_log", attributes: { message: message })
  end

  # User-scoped helpers — broadcast to a specific user's stream
  def broadcast_flash_to_user(user, type, message, auto_hide: 5000)
    return unless user

    broadcast_flash(user, type, message)
  end

  def broadcast_success_to_user(user, message, auto_hide: 5000)
    broadcast_flash_to_user(user, :notice, message, auto_hide: auto_hide)
  end

  def broadcast_error_to_user(user, message, auto_hide: 5000)
    broadcast_flash_to_user(user, :alert, message, auto_hide: auto_hide)
  end

  # Resource-scoped helpers
  def broadcast_job_in_progress(stream:, target:, title:, message:)
    Turbo::StreamsChannel.broadcast_replace_to(
      stream,
      target: target,
      partial: "admin/shared/job_in_progress",
      locals: { wrapper_id: target, title: title, message: message }
    )
  end

  def broadcast_status_to_resource(resource, feature:, partial:, locals:, stream: nil, target: nil)
    stream ||= resource
    target ||= "#{resource.model_name.param_key}_#{feature}_#{resource.id}"

    Turbo::StreamsChannel.broadcast_replace_to(stream, target: target, partial: partial, locals: locals)
  end

  def broadcast_flash_to_resource(resource, type, message, auto_hide: 5000, stream: nil)
    stream ||= resource

    Turbo::StreamsChannel.broadcast_append_to(
      stream,
      target: "flash_messages",
      partial: "admin/shared/flash_message",
      locals: { type: type.to_s, message: message, auto_hide: auto_hide }
    )
  end
end
