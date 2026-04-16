require "test_helper"
require "tempfile"

class ContractStartDateExtractorTest < ActiveSupport::TestCase
  test "uses openai extraction when api key is present" do
    uploaded_file = text_upload("Effective Date: April 2, 2026")
    extractor_singleton = OpenaiContractStartDateExtractor.singleton_class

    with_env("OPENAI_API_KEY", "test-key") do
      extractor_singleton.alias_method :original_call_for_test, :call
      extractor_singleton.define_method(:call) do |_text|
        {
          contract_start_date: "2026-04-02",
          confidence: 0.94,
          evidence: "Effective Date: April 2, 2026"
        }
      end

      begin
        result = ContractStartDateExtractor.call(uploaded_file)

        assert_equal "2026-04-02", result[:contract_start_date]
        assert_equal 0.94, result[:confidence]
        assert_match "Effective Date", result[:evidence]
        assert_equal "Effective Date: April 2, 2026", result[:document_preview]
      ensure
        extractor_singleton.alias_method :call, :original_call_for_test
        extractor_singleton.remove_method :original_call_for_test
      end
    end
  ensure
    uploaded_file&.tempfile&.close!
  end

  test "extracts contract start date from pdf upload" do
    uploaded_file = pdf_upload_with_text("Contract Start Date: 2026-04-01")

    result = ContractStartDateExtractor.call(uploaded_file)

    assert_equal "2026-04-01", result[:contract_start_date]
    assert_not_nil result[:evidence]
    assert_equal "Contract Start Date: 2026-04-01", result[:document_preview]
  ensure
    uploaded_file&.tempfile&.close!
  end

  test "extracts start date from commencement wording" do
    uploaded_file = text_upload("Commencement Date: 03/15/2026")

    result = ContractStartDateExtractor.call(uploaded_file)

    assert_equal "2026-03-15", result[:contract_start_date]
    assert_match "Commencement Date", result[:evidence]
  ensure
    uploaded_file&.tempfile&.close!
  end

  test "extracts start date from european dot format" do
    uploaded_file = text_upload("Commencement Date: 15.03.2026")

    result = ContractStartDateExtractor.call(uploaded_file)

    assert_equal "2026-03-15", result[:contract_start_date]
    assert_match "Commencement Date", result[:evidence]
  ensure
    uploaded_file&.tempfile&.close!
  end

  private

  def text_upload(text)
    tempfile = Tempfile.new([ "contract", ".txt" ])
    tempfile.write(text)
    tempfile.rewind

    ActionDispatch::Http::UploadedFile.new(
      tempfile: tempfile,
      filename: "contract.txt",
      type: "text/plain"
    )
  end

  def with_env(key, value)
    previous = ENV[key]
    ENV[key] = value
    yield
  ensure
    ENV[key] = previous
  end

  def pdf_upload_with_text(text)
    tempfile = Tempfile.new([ "contract", ".pdf" ])
    tempfile.binmode
    tempfile.write(build_pdf(text))
    tempfile.rewind

    ActionDispatch::Http::UploadedFile.new(
      tempfile: tempfile,
      filename: "contract.pdf",
      type: "application/pdf"
    )
  end

  def build_pdf(text)
    objects = []
    objects << "1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n"
    objects << "2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n"
    objects << "3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>\nendobj\n"
    objects << "4 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>\nendobj\n"

    stream_content = "BT\n/F1 24 Tf\n100 700 Td\n(#{escape_pdf_text(text)}) Tj\nET\n"
    objects << "5 0 obj\n<< /Length #{stream_content.bytesize} >>\nstream\n#{stream_content}endstream\nendobj\n"

    pdf = String.new("%PDF-1.4\n", encoding: Encoding::BINARY)
    offsets = [ 0 ]

    objects.each do |object|
      offsets << pdf.bytesize
      pdf << object
    end

    xref_start = pdf.bytesize
    pdf << "xref\n0 6\n"
    pdf << "0000000000 65535 f \n"
    offsets[1..].each do |offset|
      pdf << format("%010d 00000 n \n", offset)
    end
    pdf << "trailer\n<< /Size 6 /Root 1 0 R >>\nstartxref\n#{xref_start}\n%%EOF\n"

    pdf
  end

  def escape_pdf_text(text)
    text.gsub("\\", "\\\\").gsub("(", "\\(").gsub(")", "\\)")
  end
end
