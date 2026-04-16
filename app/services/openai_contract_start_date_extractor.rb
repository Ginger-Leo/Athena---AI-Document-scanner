# frozen_string_literal: true

require "json"
require "openai"

class OpenaiContractStartDateExtractor
  MAX_TEXT_CHARS = 15_000

  def self.call(text)
    new(text).call
  end

  def initialize(text)
    @text = text.to_s
  end

  def call
    return nil if api_key.blank?

    payload = extract_from_openai
    return nil unless payload.is_a?(Hash)

    date_value = normalize_date(payload["contract_start_date"])
    return nil if date_value.blank?

    {
      contract_start_date: date_value,
      confidence: normalize_confidence(payload["confidence"]),
      evidence: payload["evidence"].to_s.presence
    }
  rescue StandardError
    nil
  end

  private

  def api_key
    ENV["OPENAI_API_KEY"].to_s
  end

  def extract_from_openai
    client = OpenAI::Client.new(access_token: api_key)
    response = client.chat(
      parameters: {
        model: "gpt-4o-mini",
        temperature: 0,
        response_format: { type: "json_object" },
        messages: [
          {
            role: "system",
            content: <<~PROMPT
              You extract one field from contract text.
              Identify the contract start date even when phrased as Effective Date, Commencement Date,
              Start of Term, Service Start, or similar wording.
              Input dates may appear as DD.MM.YYYY, DD/MM/YYYY, MM/DD/YYYY, YYYY-MM-DD,
              or month-name formats.
              Return JSON only with keys:
              - contract_start_date (YYYY-MM-DD or null)
              - confidence (number between 0 and 1)
              - evidence (short supporting quote)
            PROMPT
          },
          {
            role: "user",
            content: "Contract text:\n\n#{@text.first(MAX_TEXT_CHARS)}"
          }
        ]
      }
    )

    raw_content = response.dig("choices", 0, "message", "content").to_s
    JSON.parse(raw_content)
  end

  def normalize_date(value)
    return nil if value.blank?

    Date.parse(value.to_s).iso8601
  rescue ArgumentError
    nil
  end

  def normalize_confidence(value)
    return nil if value.nil?

    numeric = value.to_f
    [ [ numeric, 0.0 ].max, 1.0 ].min
  end
end
