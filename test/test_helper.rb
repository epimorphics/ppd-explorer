# frozen_string_literal: true

# ActiveSupport::TestCase < Minitest::Test
# In your test_helper.rb you must have require "rails/test_help"
ENV['RAILS_ENV'] ||= 'test'
require File.expand_path('../config/environment', __dir__)
require 'rails/test_help'

# Sentry is set up only where a DSN is set, which is never in tests. Set it up
# with the app's own settings and no DSN, so nothing is sent; the tests of what
# is reported then call Sentry::TestHelper#setup_sentry_test, which captures
# events in memory.
Sentry.init { |config| SentrySettings.configure(config) }

require 'simplecov'
SimpleCov.start do
  # Exclude test and config directories from coverage analysis
  add_filter '/test/'
  add_filter '/config/'
end

# Fix compatibility with gems that expect the old MiniTest constant
# This needs to be set before requiring any minitest gems
MiniTest = Minitest unless defined?(MiniTest)

# Require minitest gems carefully to avoid conflicts
require 'minitest/rails'

# Load spec functionality without conflicting parallelize support
require 'minitest/spec'
Minitest::Spec.include ActiveSupport::Testing::Assertions

require 'mocha/minitest'
require 'json_expressions/minitest'
require 'download_helpers'
require 'api_stub_helpers'

require 'capybara/minitest'
require 'capybara/rails'
require 'selenium/webdriver'

require 'minitest/reporters'
Minitest::Reporters.use! Minitest::Reporters::SpecReporter.new

# Include Capybara DSL in test classes
module ActionDispatch
  class IntegrationTest
    include Capybara::DSL
    include ApiStubHelpers
    include Capybara::Minitest::Assertions

    def teardown
      super
      Capybara.reset_sessions!
      Capybara.use_default_driver
    end

    # Have the exceptions middleware render error responses, as it does in
    # production, where the test environment would raise the exception. Returns
    # the settings it replaced, to merge back into `env_config` afterwards.
    def render_error_pages
      env = Rails.application.env_config
      original = env.slice('action_dispatch.show_exceptions',
                           'action_dispatch.show_detailed_exceptions')
      env['action_dispatch.show_exceptions'] = :all
      env['action_dispatch.show_detailed_exceptions'] = false
      original
    end
  end
end

def params_object(params)
  ActionController::Parameters.new(params)
end

module ActiveSupport
  # Set up fixtures and such
  class TestCase
    self.file_fixture_path = 'test/fixtures/files'
  end
end

## Capybara/Selenium configuration

# Register a driver for visible Chrome using Selenium
Capybara.register_driver :chrome do |app|
  profile = Selenium::WebDriver::Chrome::Profile.new
  profile['download.default_directory'] = DownloadHelpers::PATH.to_s
  profile['download.prompt_for_download'] = false

  Capybara::Selenium::Driver.new(app, browser: :chrome, profile: profile)
end

# Register a driver for headless Chrome using Selenium
# Needs extra options to cope with file-downloading in headless Chrome. Taken
# from https://bugs.chromium.org/p/chromium/issues/detail?id=696481#c89
Capybara.register_driver :headless_chrome do |app|
  options = Selenium::WebDriver::Chrome::Options.new

  options.add_argument('--headless')
  options.add_argument('--no-sandbox')
  options.add_argument('--disable-gpu')
  options.add_argument('--disable-popup-blocking')

  options.add_preference(:download, directory_upgrade: true,
                                    prompt_for_download: false,
                                    default_directory: DownloadHelpers::PATH.to_s)

  options.add_preference(:browser, set_download_behavior: { behavior: 'allow' })

  driver = Capybara::Selenium::Driver.new(app, browser: :chrome, options: options)

  bridge = driver.browser.send(:bridge)
  path = "/session/#{bridge.session_id}/chromium/send_command"

  bridge.http.call(:post, path, cmd: 'Page.setDownloadBehavior',
                                params: {
                                  behavior: 'allow',
                                  downloadPath: DownloadHelpers::PATH.to_s
                                })

  driver
end

Capybara.register_driver :rack_test do |app|
  Capybara::RackTest::Driver.new(app, headers: { 'HTTP_USER_AGENT' => 'Capybara' })
end

# To see the Chrome window while tests are running, set this var to true
see_visible_window_while_test_run = ENV.fetch('TEST_BROWSER_VISIBLE', nil)

# Set Capybara to use Chrome via Selenium
driver = see_visible_window_while_test_run ? :chrome : :headless_chrome
Capybara.default_driver    = driver
Capybara.javascript_driver = driver

# VCR Setup
VCR.configure do |config|
  config.cassette_library_dir = 'test/fixtures/vcr_cassettes'
  config.hook_into(:faraday)
  # config.ignore_localhost = true

  # re-record every 7 days, but only if we're running in development not CI
  config.default_cassette_options = { re_record_interval: 7.days } if Rails.env.development?
end
