# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ai::ResponseParser do
  subject(:parser) { described_class.new }

  describe "#parse" do
    context "strategy 1: pure JSON" do
      it "parses a valid JSON hash" do
        result = parser.parse('{"score": 85, "reason": "good"}')
        expect(result[:score]).to eq(85)
        expect(result[:reason]).to eq("good")
        expect(result[:response_format]).to eq("json")
      end

      it "returns fallback for JSON arrays" do
        result = parser.parse("[1, 2, 3]")
        expect(result[:response_format]).to eq("fallback")
      end
    end

    context "strategy 2: JSON code block" do
      it "extracts JSON from markdown code block" do
        response = "Here is the result:\n```json\n{\"score\": 85}\n```\nHope that helps!"
        result = parser.parse(response)
        expect(result[:score]).to eq(85)
        expect(result[:response_format]).to eq("json_from_markdown")
      end
    end

    context "strategy 3: embedded JSON" do
      it "extracts JSON object from prose" do
        response = 'Here is the result: {"score": 85, "reason": "good"} hope that helps'
        result = parser.parse(response)
        expect(result[:score]).to eq(85)
        expect(result[:response_format]).to eq("json_embedded")
      end
    end

    context "strategy 4: repaired JSON" do
      it "fixes excess closing braces" do
        result = parser.parse('{"score": 85}}')
        expect(result[:score]).to eq(85)
        expect(result[:response_format]).to eq("json_repaired")
      end

      it "closes truncated JSON" do
        result = parser.parse('{"score": 85, "reason": "goo')
        expect(result[:score]).to eq(85)
        expect(result[:response_format]).to eq("json_repaired")
      end
    end

    context "strategy 5: fallback" do
      it "wraps plain text" do
        result = parser.parse("Just some text")
        expect(result[:content]).to eq("Just some text")
        expect(result[:response_format]).to eq("fallback")
      end
    end

    context "blank input" do
      it "handles nil" do
        result = parser.parse(nil)
        expect(result[:content]).to eq("")
        expect(result[:response_format]).to eq("fallback")
      end

      it "handles empty string" do
        result = parser.parse("")
        expect(result[:content]).to eq("")
        expect(result[:response_format]).to eq("fallback")
      end
    end
  end

  describe "options" do
    it "uses custom fallback_key" do
      parser = described_class.new(fallback_key: :profile_content)
      result = parser.parse("Some text")
      expect(result[:profile_content]).to eq("Some text")
    end

    it "applies default_values for missing keys" do
      parser = described_class.new(default_values: { score: 0 })
      result = parser.parse('{"reason": "ok"}')
      expect(result[:score]).to eq(0)
      expect(result[:reason]).to eq("ok")
    end

    it "validates required_keys in non-strict mode" do
      parser = described_class.new(required_keys: [:score])
      result = parser.parse('{"reason": "ok"}')
      expect(result[:reason]).to eq("ok")
    end

    it "raises on missing required_keys in strict mode" do
      parser = described_class.new(required_keys: [:score], strict: true)
      expect { parser.parse!('{"reason": "ok"}') }.to raise_error(Ai::ResponseParser::ParseError)
    end

    it "preserves string keys when symbolize_keys: false" do
      parser = described_class.new(symbolize_keys: false)
      result = parser.parse('{"score": 85}')
      expect(result["score"]).to eq(85)
    end
  end

  describe "#parse!" do
    it "raises on fallback in strict mode" do
      parser = described_class.new(strict: true)
      expect { parser.parse!("Just text") }.to raise_error(Ai::ResponseParser::ParseError)
    end

    it "returns normally for valid JSON" do
      parser = described_class.new(strict: true)
      result = parser.parse!('{"score": 85}')
      expect(result[:score]).to eq(85)
    end
  end
end
