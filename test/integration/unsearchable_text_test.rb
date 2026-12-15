# frozen_string_literal: true

require 'test_helper'
require 'sentry/test_helper'

# Search text the Data Services API can't search for yet: it starts or ends with a
# non-ASCII character, and the API rejects the query with a 400 (#401). The user
# gets a 400 saying so, not a 500. Followed through the real data_services_api gem,
# with only the HTTP connection replaced.
class UnsearchableTextTest < ActionDispatch::IntegrationTest
  include Sentry::TestHelper

  POSTCODE = { postcode: 'TR15 2AE' }.freeze

  before do
    @original_env = render_error_pages
    stub_api_connection { [400, {}, 'Unable to parse Lucene query'] }
  end

  after { Rails.application.env_config.merge!(@original_env) }

  def search(params, path = search_index_path)
    @internal_errors = internal_errors_during do
      VCR.turned_off { get path, params: POSTCODE.merge(params) }
    end
  end

  describe 'A rejected search for text the API cannot search' do
    it 'should respond with 400 and say why on the search page' do
      search({ paon: 'bé' })

      assert_response :bad_request
      assert_includes response.body, 'Request not understood'
      assert_includes response.body, 'starts or ends with an accented letter or a symbol'
    end

    it 'should do the same for any text field' do
      search({ street: 'X BRONTË' })

      assert_response :bad_request
      assert_includes response.body, 'X BRONTË'
    end

    it 'should respond with 400 as plain text on a data download' do
      search({ paon: '9¼' }, '/ppd_data.csv')

      assert_response :bad_request
      assert_equal 'Bad Request', response.body
    end

    it 'should respond with 400 when the query is explained' do
      search({ paon: 'bé', explain: true }, '/ppd_data')

      assert_response :bad_request
    end

    it 'should not count it as an internal application error' do
      search({ paon: 'bé' })

      assert_equal 0, @internal_errors
    end

    it 'should not report it to Sentry' do
      setup_sentry_test

      search({ paon: 'bé' })

      assert_empty sentry_events.grep(Sentry::ErrorEvent)
    ensure
      teardown_sentry_test
    end
  end

  # Any other rejected query is still a bug in ppd
  describe 'A rejected search for text the API can search' do
    it 'should respond with 500' do
      search({ paon: 'aéb' })

      assert_response :internal_server_error
      assert_equal 1, @internal_errors
    end
  end
end
