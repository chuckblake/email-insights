# frozen_string_literal: true

class Ai::ResponseParser
  class ParseError < StandardError; end

  JSON_CODE_BLOCK_PATTERN = /```json\s*([\s\S]*?)\s*```/m
  JSON_OBJECT_PATTERN = /\{[\s\S]*\}/m

  attr_reader :options

  def initialize(options = {})
    @options = {
      fallback_key: :content,
      required_keys: [],
      default_values: {},
      symbolize_keys: true,
      strict: false,
      logger: Rails.logger
    }.merge(options)
  end

  def parse(response)
    return fallback_response("") if response.blank?

    result = try_pure_json(response) ||
             try_json_code_block(response) ||
             try_embedded_json(response) ||
             try_repaired_json(response) ||
             fallback_response(response)

    result = apply_defaults(result)
    result = validate_required_keys(result)
    result
  end

  def parse!(response)
    result = parse(response)

    if result[:response_format] == "fallback" && options[:strict]
      raise ParseError, "Failed to parse JSON from response"
    end

    result
  end

  private

  def logger
    options[:logger]
  end

  def try_pure_json(response)
    parsed = JSON.parse(response.strip)
    return nil unless parsed.is_a?(Hash)

    logger.info "[Ai::ResponseParser] Parsed pure JSON with keys: #{parsed.keys.join(', ')}"
    normalize_result(parsed, "json")
  rescue JSON::ParserError
    nil
  end

  def try_json_code_block(response)
    match = response.match(JSON_CODE_BLOCK_PATTERN)
    return nil unless match

    parsed = JSON.parse(match[1])
    return nil unless parsed.is_a?(Hash)

    logger.info "[Ai::ResponseParser] Extracted JSON from markdown code block"
    normalize_result(parsed, "json_from_markdown")
  rescue JSON::ParserError
    nil
  end

  def try_embedded_json(response)
    match = response.match(JSON_OBJECT_PATTERN)
    return nil unless match

    json_candidate = match[0]
    return nil if json_candidate.length < 10

    parsed = JSON.parse(json_candidate)
    return nil unless parsed.is_a?(Hash)

    logger.info "[Ai::ResponseParser] Extracted embedded JSON"
    normalize_result(parsed, "json_embedded")
  rescue JSON::ParserError
    nil
  end

  def try_repaired_json(response)
    json_str = extract_json_string(response)
    return nil unless json_str&.start_with?("{")

    try_strip_excess_braces(json_str) || try_close_truncated(json_str)
  end

  def extract_json_string(response)
    str = response.strip
    str = str.sub(/\A```json\s*/m, "").sub(/\s*```\z/m, "").strip
    str.presence
  end

  def try_strip_excess_braces(json_str)
    excess = json_str.count("}") - json_str.count("{")
    return nil if excess <= 0

    repaired = json_str
    excess.times { repaired = repaired.sub(/\}\s*\z/, "") }

    parsed = JSON.parse(repaired)
    return nil unless parsed.is_a?(Hash)

    logger.info "[Ai::ResponseParser] Repaired JSON by removing #{excess} excess closing brace(s)"
    normalize_result(parsed, "json_repaired")
  rescue JSON::ParserError
    nil
  end

  def try_close_truncated(json_str)
    return nil if json_str.end_with?("}")

    base = json_str.sub(/,\s*\z/, "")
    prefixes = ["", "\"", "\"]"]
    deficit = [json_str.count("{") - json_str.count("}"), 1].max

    prefixes.each do |prefix|
      candidate = base + prefix + ("}" * deficit)
      parsed = JSON.parse(candidate)
      return normalize_result(parsed, "json_repaired") if parsed.is_a?(Hash)
    rescue JSON::ParserError
      next
    end

    nil
  end

  def fallback_response(response)
    if response.present?
      logger.warn "[Ai::ResponseParser] No JSON found, wrapping as #{options[:fallback_key]}"
    end

    {
      options[:fallback_key] => response,
      response_format: "fallback"
    }
  end

  def normalize_result(parsed, format)
    result = options[:symbolize_keys] ? parsed.deep_symbolize_keys : parsed
    result[:response_format] = format unless result.key?(:response_format)
    result
  end

  def apply_defaults(result)
    return result if options[:default_values].empty?

    options[:default_values].each do |key, default_value|
      key = key.to_sym if options[:symbolize_keys]
      result[key] = default_value unless result.key?(key)
    end

    result
  end

  def validate_required_keys(result)
    return result if options[:required_keys].empty?

    missing_keys = options[:required_keys].select do |key|
      key = key.to_sym if options[:symbolize_keys]
      !result.key?(key)
    end

    if missing_keys.any?
      message = "Missing required keys: #{missing_keys.join(', ')}"

      if options[:strict]
        raise ParseError, message
      else
        logger.warn "[Ai::ResponseParser] #{message}"
      end
    end

    result
  end
end
