require "test_helper"
require "tempfile"

class HomepageTest < ActionDispatch::IntegrationTest
  test "root redirects to login when not logged in" do
    get root_path

    assert_redirected_to new_session_path

    follow_redirect!
    assert_response :success
    assert_select "h1", text: "Log in"
  end

  test "root shows logout button when logged in" do
    user = User.create!(
      email: "mini-task@example.com",
      password: "password123",
      password_confirmation: "password123"
    )

    post session_path, params: { email: user.email, password: "password123" }
    follow_redirect!

    assert_response :success
    assert_select "button", text: "Log out"
  end

  test "multiple files upload renders proof and evidence for each file" do
    user = User.create!(
      email: "multi-scan@example.com",
      password: "password123",
      password_confirmation: "password123"
    )

    post session_path, params: { email: user.email, password: "password123" }
    follow_redirect!

    extractor_singleton = OpenaiContractStartDateExtractor.singleton_class
    extractor_singleton.alias_method :original_call_for_multi_test, :call
    extractor_singleton.define_method(:call) do |text|
      if text.include?("First contract")
        {
          contract_start_date: "2026-02-01",
          confidence: 0.91,
          evidence: "Effective Date: 01.02.2026"
        }
      elsif text.include?("Second contract")
        {
          contract_start_date: "2026-03-15",
          confidence: 0.88,
          evidence: "Commencement Date: 15.03.2026"
        }
      else
        nil
      end
    end

    first_file, first_tempfile = rack_uploaded_text_file("First contract\nEffective Date: 01.02.2026")
    second_file, second_tempfile = rack_uploaded_text_file("Second contract\nCommencement Date: 15.03.2026")

    post upload_file_path, params: { files: { "0" => first_file, "1" => second_file } }, as: :multipart

    assert_redirected_to root_path
    assert_equal "multiple", @request.flash[:active_tab]
    assert_equal "Found 2 contract start dates.", @request.flash[:notice]
    assert_equal 2, Array(@request.flash[:scan_results]).size
    assert_equal "2026-02-01", @request.flash[:scan_results][0][:contract_start_date]
    assert_equal "2026-03-15", @request.flash[:scan_results][1][:contract_start_date]
  ensure
    extractor_singleton.alias_method :call, :original_call_for_multi_test
    extractor_singleton.remove_method :original_call_for_multi_test
    first_tempfile&.close!
    second_tempfile&.close!
  end

  private

  def rack_uploaded_text_file(content)
    tempfile = Tempfile.new([ "contract", ".txt" ])
    tempfile.write(content)
    tempfile.rewind

    [ Rack::Test::UploadedFile.new(tempfile.path, "text/plain"), tempfile ]
  end
end
