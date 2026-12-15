# frozen_string_literal: true

# Controller for downloading data
class PpdDataController < ApplicationController
  include DsapiTurtleFormatter

  MAX_DOWNLOAD_RESULTS = 1_000_000

  # Above this number of results in a resultset, we write the CSV to a file first
  LARGE_RESULTSET_THRESHOLD = 1000

  def show
    preferences = UserPreferences.new(params)

    if explanation?
      show_sparql_explanation(preferences)
    else
      download_data(preferences)
    end
  end

  private

  def explanation?
    params[:explain]
  end

  def download_header
    DownloadRecord::DOWNLOAD_COLUMNS
      .pluck(:header)
      .join(',')
  end

  def show_sparql_explanation(preferences)
    explanation = ExplainCommand.new(preferences).load_explanation
    redirect_to "/app/qonsole?q=#{URI.encode_www_form_component(explanation[:sparql])}"
  end

  # The download page, or the data as CSV or Turtle. `respond_to` raises
  # ActionController::UnknownFormat for any other format, which Rails answers
  # with 406 Not Acceptable. HTML comes first, so it is chosen for `Accept: */*`.
  def download_data(preferences)
    @preferences = preferences

    respond_to do |format|
      format.html { render 'show' }
      format.csv { download_csv(preferences) }
      format.ttl { download_ttl(preferences) }
    end
  end

  # Only CSV has column headers, so `header` applies to CSV only
  def download_csv(preferences)
    headers = download_header if preferences.param('header')
    query_command = load_download_results(preferences)

    if query_command.size > LARGE_RESULTSET_THRESHOLD
      render_csv_file(query_command, headers)
    else
      @query_command = query_command
      render(headers ? 'show_with_header' : 'show', locals: { headers: headers })
    end
  end

  def download_ttl(preferences)
    @query_command = load_download_results(preferences)
    render 'show'
  end

  def load_download_results(preferences)
    QueryCommand.new(preferences, true).tap do |query_command|
      query_command.load_query_results(limit: :all, download: true, max: MAX_DOWNLOAD_RESULTS)
    end
  end

  def render_csv_file(query_command, headers)
    csv_file = write_csv_file(query_command, headers)
    send_file(csv_file, filename: 'ppd_data.csv', type: 'text/csv')
  ensure
    csv_file&.close
  end

  def write_csv_file(query_command, headers)
    file = Tempfile.new(%w[ppd_data csv])

    File.open(file, 'w') do |f|
      f << headers << "\n" if headers
      write_csv_rows(query_command, f)
    end

    file
  end

  def write_csv_rows(query_command, file)
    query_command.search_results.each_transaction do |sr|
      DownloadRecord.new(sr).each_column { |csv_value| file << csv_value }
      file << "\n"
    end
  end
end
