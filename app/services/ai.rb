# frozen_string_literal: true

# Ai namespace and error hierarchy.
#
# This file is the Zeitwerk "namespace file" for the ai/ directory.
# It's loaded automatically when any Ai:: constant is first referenced,
# ensuring error classes are always available before any client code runs.
#
module Ai
  class Error < StandardError
    attr_reader :original_error

    def initialize(message = nil, original_error: nil)
      @original_error = original_error
      super(message)
    end
  end

  class RateLimitError < Error
    attr_reader :retry_after

    def initialize(message = nil, original_error: nil, retry_after: nil)
      @retry_after = retry_after
      super(message, original_error: original_error)
    end
  end

  class AuthenticationError < Error; end
  # Raised by Ai::Budget when an account's monthly AI spend cap is reached.
  class BudgetExceededError < Error; end
  class TimeoutError < Error; end
  class ConnectionError < Error; end
  class InvalidRequestError < Error; end
  class ModelError < Error; end
  class ExecutionError < Error; end
  class UnsupportedOperationError < Error; end
end
