require "application_system_test_case"
require "tempfile"
require "securerandom"

class ContractScanTest < ApplicationSystemTestCase
  test "scan file returns true when ai finds a start date" do
    assert scan_finds_start_date?("Master Services Agreement\nThis agreement will go live at the beginning of Q2.", "2026-06-01", "Master Services Agreement")
  end

  test "scan file returns false when ai cannot find a start date" do
    assert_not scan_finds_start_date?("Master Services Agreement\nThis agreement talks about services but has no commencement details.", nil, "Master Services Agreement")
  end

  private

  def scan_finds_start_date?(content, expected_date, preview_line)
    uploaded_file = text_upload(content)
    extractor_singleton = OpenaiContractStartDateExtractor.singleton_class
    user = User.create!(
      email: "system-scan-#{SecureRandom.hex(4)}@example.com",
      password: "password123",
      password_confirmation: "password123"
    )

    extractor_singleton.alias_method :original_call_for_system_test, :call
    extractor_singleton.define_method(:call) do |text|
      if text.include?("go live") || text.include?("start date")
        {
          contract_start_date: expected_date,
          confidence: 0.97,
          evidence: "AI found a start date in the contract text."
        }
      else
        nil
      end
    end

    visit new_session_path
    fill_in "Email", with: user.email
    fill_in "Password", with: "password123"
    click_button "Log in"

    visit root_path
    attach_file "file", uploaded_file.path
    click_button "scan file"

    if expected_date.present?
      formatted_date = Date.parse(expected_date).strftime("%d.%m.%Y")
      assert page.has_text?("Contract start date: #{formatted_date}")
      assert page.has_text?("Proof of scan")
      assert page.has_text?("First line: #{preview_line}")
      true
    else
      assert page.has_text?("Could not find a contract start date in that file.")
      assert page.has_text?("Proof of scan")
      assert page.has_text?("First line: #{preview_line}")
      false
    end
  ensure
    extractor_singleton.alias_method :call, :original_call_for_system_test
    extractor_singleton.remove_method :original_call_for_system_test
    uploaded_file&.tempfile&.close!
  end

  def text_upload(content)
    tempfile = Tempfile.new([ "contract", ".txt" ])
    tempfile.write(content)
    tempfile.rewind

    ActionDispatch::Http::UploadedFile.new(
      tempfile: tempfile,
      filename: "contract.txt",
      type: "text/plain"
    )
  end
end
