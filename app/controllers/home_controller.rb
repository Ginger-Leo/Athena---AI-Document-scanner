class HomeController < ApplicationController
  before_action :require_user

  def index
  end

  def upload
    uploaded_files = selected_uploaded_files

    unless uploaded_files.present?
      flash[:alert] = "Please choose a file to upload."
      flash[:active_tab] = params[:files].present? ? "multiple" : "single"
      return redirect_to root_path
    end

    results = uploaded_files.map { |uploaded_file| scan_uploaded_file(uploaded_file) }

    if uploaded_files.length == 1
      result = results.first

      if result[:contract_start_date].present?
        details = []
        details << "confidence: #{(result[:confidence].to_f * 100).round}%" if result[:confidence].present?
        details << "evidence: #{result[:evidence]}" if result[:evidence].present?

        suffix = details.any? ? " (#{details.join(' | ')})" : ""
        flash[:notice] = "Contract start date: #{display_date(result[:contract_start_date])}#{suffix}"
      else
        flash[:alert] = result[:error] || "Could not find a contract start date in that file."
      end

      flash[:scan_preview] = result[:document_preview] if result[:document_preview].present?
      flash[:active_tab] = "single"
    else
      flash[:scan_results] = results
      flash[:active_tab] = "multiple"

      found_count = results.count { |result| result[:contract_start_date].present? }
      flash[:notice] = if found_count.positive?
        "Found #{found_count} contract start date#{'s' if found_count != 1}."
      else
        "Could not find a contract start date in the uploaded files."
      end
    end

    # Ensure the uploaded tempfile is disposed after processing.
    uploaded_files.each do |uploaded_file|
      next unless uploaded_file.respond_to?(:tempfile) && uploaded_file.tempfile.respond_to?(:close!)

      uploaded_file.tempfile.close!
    end

    redirect_to root_path
  end

  private

  def display_date(value)
    Date.parse(value.to_s).strftime("%d.%m.%Y")
  rescue ArgumentError, TypeError
    value.to_s
  end

  def selected_uploaded_files
    raw_files = if params[:files].present?
      files_param = params[:files]
      if files_param.respond_to?(:values)
        files_param.values
      else
        Array(files_param)
      end
    else
      [ params[:file] ]
    end

    raw_files.flatten.compact.select do |uploaded_file|
      uploaded_file.respond_to?(:original_filename) && uploaded_file.respond_to?(:tempfile)
    end
  end

  def scan_uploaded_file(uploaded_file)
    result = ContractStartDateExtractor.call(uploaded_file)

    result.merge(
      file_name: uploaded_file.original_filename,
      display_contract_start_date: result[:contract_start_date].present? ? display_date(result[:contract_start_date]) : nil
    )
  end
end
