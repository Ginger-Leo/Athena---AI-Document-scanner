# frozen_string_literal: true

require "pdf-reader"

class ContractStartDateExtractor
  SUPPORTED_EXTENSIONS = %w[.txt .md .pdf .csv].freeze
  START_DATE_HINTS = /start\s*date|effective\s*date|commencement\s*date|commencement|term\s+begins|begins\s+on|starts\s+on|service\s+start/i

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
    lines = text.each_line.map(&:strip)

    lines.each_with_index do |line, index|
      next unless line.match?(START_DATE_HINTS)

      # Include adjacent lines because PDFs often split labels and values.
      context = [ lines[index - 1], line, lines[index + 1] ].compact.join(" ")
      date = parse_first_date(context)
      return [ date, line ] if date
    end

    lines.each do |line|
      date = parse_first_date(line)
      next unless date

      # Prefer likely contractual timeline lines over random dates.
      if line.match?(/agreement|contract|term|commence|start|effective|execution|service/i)
        return [ date, line ]
      end
    end

    fallback_date = parse_first_date(text)
    [ fallback_date, fallback_date ? "Matched a date pattern in document text." : nil ]
  end

  def parse_first_date(value)
    # Try common contract date formats before falling back to Date.parse.
    patterns = [
      /\b\d{4}-\d{2}-\d{2}\b/,
      /\b\d{1,2}\/\d{1,2}\/\d{4}\b/,
      /\b\d{1,2}\.\d{1,2}\.\d{4}\b/,
      /\b\d{1,2}-\d{1,2}-\d{4}\b/,
      /\b(?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]*\s+\d{1,2},\s+\d{4}\b/i
    ]

    patterns.each do |pattern|
      match = value.match(pattern)
      next unless match

      parsed = parse_date_string(match[0])
      return parsed if parsed
    end

    safely_parse_date(value)
  end

  def parse_date_string(value)
    formats = [
      "%Y-%m-%d",
      "%m/%d/%Y",
      "%d/%m/%Y",
      "%d.%m.%Y",
      "%m-%d-%Y",
      "%d-%m-%Y",
      "%B %d, %Y",
      "%b %d, %Y"
    ]

    formats.each do |format|
      begin
        return Date.strptime(value, format).iso8601
      rescue ArgumentError
        next
      end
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
