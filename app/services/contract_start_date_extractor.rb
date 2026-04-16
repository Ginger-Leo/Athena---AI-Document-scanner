# frozen_string_literal: true

require "pdf-reader"

class ContractStartDateExtractor
  SUPPORTED_EXTENSIONS = %w[.txt .md .csv].freeze

  def self.call(uploaded_file)
    new(uploaded_file).call
  end

  def initialize(uploaded_file)
    @uploaded_file = uploaded_file
  end

  def call
    text = extract_text
    return { contract_start_date: nil, error: "Only plain text and PDF files are supported right now." } if text.blank?

    document_preview = first_non_empty_line(text)

    ai_result = OpenaiContractStartDateExtractor.call(text)
    if ai_result&.dig(:contract_start_date).present?
      return ai_result.merge(document_preview: document_preview)
    end

    date_value, evidence = find_start_date(text)

    if date_value
      { contract_start_date: date_value, evidence: evidence, document_preview: document_preview }
    else
      { contract_start_date: nil, error: "Could not find a contract start date in that file.", document_preview: document_preview }
    end
  rescue StandardError
    { contract_start_date: nil, error: "Could not scan that file. Please try another file." }
  ensure
    @uploaded_file.rewind if @uploaded_file.respond_to?(:rewind)
  end

  private

  def extract_text
    content_type = @uploaded_file.content_type.to_s
    extension = File.extname(@uploaded_file.original_filename.to_s).downcase

    return extract_pdf_text if content_type == "application/pdf" || extension == ".pdf"
    return @uploaded_file.read.to_s if content_type.start_with?("text/")
    return @uploaded_file.read.to_s if SUPPORTED_EXTENSIONS.include?(extension)

    nil
  end

  def extract_pdf_text
    return nil unless @uploaded_file.respond_to?(:tempfile) && @uploaded_file.tempfile.respond_to?(:path)

    reader = PDF::Reader.new(@uploaded_file.tempfile.path)
    reader.pages.map(&:text).join("\n")
  rescue PDF::Reader::MalformedPDFError, Errno::ENOENT, ArgumentError
    nil
  end

  def first_non_empty_line(text)
    text.each_line.map(&:strip).find(&:present?) || text.lines.first.to_s.strip
  end

  def find_start_date(text)
    text.each_line do |line|
      next unless line.match?(/start\s*date|effective\s*date/i)

      date = parse_first_date(line)
      return [ date, line.strip ] if date
    end

    fallback_date = parse_first_date(text)
    [ fallback_date, fallback_date ? "Matched a date pattern in document text." : nil ]
  end

  def parse_first_date(value)
    # Try common contract date formats before falling back to Date.parse.
    patterns = [
      /\b\d{4}-\d{2}-\d{2}\b/,
      /\b\d{1,2}\/\d{1,2}\/\d{4}\b/,
      /\b\d{1,2}-\d{1,2}-\d{4}\b/,
      /\b(?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]*\s+\d{1,2},\s+\d{4}\b/i
    ]

    patterns.each do |pattern|
      match = value.match(pattern)
      next unless match

      parsed = safely_parse_date(match[0])
      return parsed if parsed
    end

    safely_parse_date(value)
  end

  def safely_parse_date(value)
    parsed = Date.parse(value)
    parsed.iso8601
  rescue ArgumentError
    nil
  end
end
