# frozen_string_literal: true

require 'test_helper'
require 'sentry/test_helper'

# Downloads from ppd_data#show, followed through the real data_services_api gem
# with only the HTTP connection replaced. The download page and the CSV and Turtle
# downloads work; any other format is refused with 406 rather than failing with a
# 500 (#403).
class DataDownloadTest < ActionDispatch::IntegrationTest
  include Sentry::TestHelper

  SEARCH = { postcode: 'BS39 5SF' }.freeze

  before do
    @original_env = render_error_pages
    record = JSON.parse(file_fixture('search-result.json').read)
    body = { meta: {}, items: [record] }.to_json
    stub_api_connection { [200, { 'Content-Type' => 'application/json' }, body] }
  end

  after { Rails.application.env_config.merge!(@original_env) }

  def download(path, params = {}, headers = {})
    @internal_errors = internal_errors_during do
      VCR.turned_off { get path, params: SEARCH.merge(params), headers: headers }
    end
  end

  describe 'A supported format' do
    it 'should show the download page as HTML' do
      download '/ppd_data'

      assert_response :ok
      assert_includes response.body, 'Download the selected data as'
    end

    it 'should download CSV without column headers' do
      download '/ppd_data.csv'

      assert_response :ok
      assert_equal 'text/csv', response.media_type
      assert_includes response.body, 'F9AADC37-9F3D-4CAD-9868-918AED037D20'
      assert_not_includes response.body, 'unique_id'
    end

    it 'should download CSV with column headers when asked' do
      download '/ppd_data.csv', header: true

      assert_response :ok
      assert response.body.start_with?('unique_id,'), 'expected the header row first'
      assert_includes response.body, 'F9AADC37-9F3D-4CAD-9868-918AED037D20'
    end

    it 'should download Turtle' do
      download '/ppd_data.ttl'

      assert_response :ok
      assert_includes response.body, '@prefix rdf:'
    end
  end

  # `header` asks for column headers, which only CSV has. Other formats ignore it.
  describe 'header=true with a format other than CSV' do
    it 'should show the download page when no format is given' do
      download '/ppd_data', header: true

      assert_response :ok
      assert_includes response.body, 'Download the selected data as'
    end

    ['*/*', 'text/html'].each do |accept|
      it "should show the download page for Accept: #{accept}" do
        download '/ppd_data', { header: true }, { 'Accept' => accept }

        assert_response :ok
        assert_equal 'text/html', response.media_type
      end
    end

    it 'should download CSV with column headers for Accept: text/csv' do
      download '/ppd_data', { header: true }, { 'Accept' => 'text/csv' }

      assert_response :ok
      assert response.body.start_with?('unique_id,'), 'expected the header row first'
    end

    it 'should download Turtle without column headers' do
      download '/ppd_data.ttl', header: true

      assert_response :ok
      assert_includes response.body, '@prefix rdf:'
    end
  end

  describe 'An unsupported format' do
    %w[json xml].each do |format|
      it "should refuse .#{format} with 406, without counting an internal error" do
        download "/ppd_data.#{format}", town: 'PLYMOUTH'

        assert_response :not_acceptable
        assert_equal 0, @internal_errors
      end
    end

    it 'should not report it to Sentry' do
      setup_sentry_test

      download '/ppd_data.json'

      assert_empty sentry_events.grep(Sentry::ErrorEvent)
    ensure
      teardown_sentry_test
    end
  end
end
