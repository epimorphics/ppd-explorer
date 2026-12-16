# frozen_string_literal: true

require 'test_helper'

# Unit tests on the Sentry settings in config/initializers/sentry.rb
class SentrySettingsTest < ActiveSupport::TestCase
  describe 'SentrySettings.validate!' do
    STANDARD = {
      'SENTRY_DSN' => 'https://key@sentry.example.com/1',
      'SENTRY_ENVIRONMENT' => 'staging',
      'SENTRY_DEPLOYMENT' => 'preprod'
    }.freeze

    # Local development and CI: Sentry is off, and nothing else is needed
    it 'should accept no DSN, whatever else is set' do
      assert_nil SentrySettings.validate!({})
      assert_nil SentrySettings.validate!('SENTRY_DSN' => '', 'SENTRY_ENVIRONMENT' => 'prod')
    end

    %w[production staging development].each do |environment|
      it "should accept a DSN with the #{environment} environment and a deployment" do
        assert_nil SentrySettings.validate!(STANDARD.merge('SENTRY_ENVIRONMENT' => environment))
      end
    end

    %w[SENTRY_ENVIRONMENT SENTRY_DEPLOYMENT].each do |name|
      it "should reject a DSN without #{name}, naming it" do
        error = assert_raises(ArgumentError) { SentrySettings.validate!(STANDARD.except(name)) }

        assert_includes error.message, name
      end
    end

    it 'should name both when neither is set' do
      error = assert_raises(ArgumentError) { SentrySettings.validate!(STANDARD.slice('SENTRY_DSN')) }

      assert_includes error.message, 'SENTRY_ENVIRONMENT and SENTRY_DEPLOYMENT'
    end

    # A deployment name where entrypoint.sh's bridge did not translate it
    %w[prod preprod dev test].each do |environment|
      it "should reject the environment #{environment.inspect}, naming it" do
        error = assert_raises(ArgumentError) do
          SentrySettings.validate!(STANDARD.merge('SENTRY_ENVIRONMENT' => environment))
        end

        assert_includes error.message, environment.inspect
      end
    end
  end

  describe 'SentrySettings.configure' do
    before do
      @config = Sentry::Configuration.new
      SentrySettings.configure(@config)
    end

    it 'should name the release after the repository' do
      assert_equal "ppd-explorer@#{Version::VERSION}", @config.release
    end

    it 'should report errors only, with no tracing or profiling' do
      assert_nil @config.traces_sample_rate
      assert_nil @config.profiles_sample_rate
    end

    it 'should not report failures of the Data Services API' do
      assert_includes @config.excluded_exceptions, 'ApiUnavailableError'
      assert_includes @config.excluded_exceptions, 'ApiBadResponseError'
    end
  end
end
