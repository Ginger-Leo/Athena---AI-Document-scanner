require "test_helper"

class OpenaiContractStartDateExtractorLiveTest < ActiveSupport::TestCase
  test "live ai returns one start date when two candidates are present" do
    skip "Set RUN_LIVE_AI_TESTS=1 and OPENAI_API_KEY to run this test" unless run_live_ai_tests?

    contract_text = <<~TEXT
      Master Services Agreement
      Effective Date: 01.02.2026
      Service Start Date: 15.03.2026
      The parties agree the term begins on the Service Start Date.
    TEXT

    result = OpenaiContractStartDateExtractor.call(contract_text)

    assert_not_nil result, "Expected a response hash from OpenAI"
    assert result[:contract_start_date].present?, "Expected OpenAI to return a contract_start_date"
    assert_includes [ "2026-02-01", "2026-03-15" ], result[:contract_start_date]

    # This output helps you see which date the model selected in the two-date scenario.
    puts "OpenAI selected contract_start_date=#{result[:contract_start_date]}, evidence=#{result[:evidence]}"
  end

  private

  def run_live_ai_tests?
    ENV["RUN_LIVE_AI_TESTS"] == "1" && ENV["OPENAI_API_KEY"].present?
  end
end
