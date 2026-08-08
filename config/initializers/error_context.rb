# frozen_string_literal: true

# Lazily add user and account context to error reports — only evaluated when
# an error is actually reported. Sentry subscribes to the Rails error
# reporter, so this context flows into Sentry events.
#
# Defensive by design: error-reporting middleware must never raise, or it
# masks the original error.
Rails.error.add_middleware ->(_error, context:, **) do
  context.merge(
    user_id: Current.user&.id,
    true_user_id: Current.true_user&.id,
    account_id: Current.user&.account_id
  )
rescue StandardError
  context
end
