# frozen_string_literal: true

require 'test_helper'

# The page banner names the deployment as ops know it, outside production
class EnvironmentHelperTest < ActionView::TestCase
  def with_deployment(name)
    original = ENV.fetch('SENTRY_DEPLOYMENT', nil)
    ENV['SENTRY_DEPLOYMENT'] = name
    yield
  ensure
    ENV['SENTRY_DEPLOYMENT'] = original
  end

  describe 'EnvironmentHelper' do
    it 'should name the deployment, not the Sentry environment' do
      with_deployment('dev') do
        assert_equal '[dev] ', EnvironmentHelper.environment_title
      end
    end

    it 'should show nothing in production' do
      with_deployment('prod') do
        assert_nil EnvironmentHelper.environment_title
        assert_nil EnvironmentHelper.environment_label
      end
    end

    it 'should say development where no deployment is set' do
      [nil, ''].each do |name|
        with_deployment(name) do
          assert_equal '[development] ', EnvironmentHelper.environment_title
        end
      end
    end
  end
end
