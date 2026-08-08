# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Ai error hierarchy" do
  describe Ai::Error do
    it "inherits from StandardError" do
      expect(Ai::Error.superclass).to eq(StandardError)
    end

    it "stores message and original_error" do
      original = RuntimeError.new("provider error")
      error = Ai::Error.new("wrapped", original_error: original)

      expect(error.message).to eq("wrapped")
      expect(error.original_error).to eq(original)
    end

    it "works without original_error" do
      error = Ai::Error.new("simple")
      expect(error.message).to eq("simple")
      expect(error.original_error).to be_nil
    end
  end

  describe Ai::RateLimitError do
    it "inherits from Ai::Error" do
      expect(Ai::RateLimitError.superclass).to eq(Ai::Error)
    end

    it "stores retry_after" do
      error = Ai::RateLimitError.new("slow down", retry_after: 30)
      expect(error.retry_after).to eq(30)
      expect(error.message).to eq("slow down")
    end

    it "is rescuable as Ai::Error" do
      expect {
        raise Ai::RateLimitError, "rate limited"
      }.to raise_error(Ai::Error)
    end
  end

  describe "all error classes" do
    let(:error_classes) do
      [
        Ai::AuthenticationError,
        Ai::BudgetExceededError,
        Ai::TimeoutError,
        Ai::ConnectionError,
        Ai::InvalidRequestError,
        Ai::ModelError,
        Ai::ExecutionError,
        Ai::UnsupportedOperationError
      ]
    end

    it "all inherit from Ai::Error" do
      error_classes.each do |klass|
        expect(klass.superclass).to eq(Ai::Error),
          "Expected #{klass} to inherit from Ai::Error"
      end
    end

    it "all store original_error" do
      original = RuntimeError.new("cause")
      error_classes.each do |klass|
        error = klass.new("msg", original_error: original)
        expect(error.original_error).to eq(original),
          "Expected #{klass} to store original_error"
      end
    end

    it "all are rescuable individually" do
      error_classes.each do |klass|
        expect { raise klass, "test" }.to raise_error(klass)
      end
    end
  end
end
