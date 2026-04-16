class HomeController < ApplicationController
  before_action :require_user

  def index
  end

  def upload
    uploaded_file = params[:file]

    unless uploaded_file.present?
      flash[:alert] = "Please choose a file to upload."
      return redirect_to root_path
    end

    result = ContractStartDateExtractor.call(uploaded_file)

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

    # Ensure the uploaded tempfile is disposed after processing.
    if uploaded_file.respond_to?(:tempfile) && uploaded_file.tempfile.respond_to?(:close!)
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
end
