# frozen_string_literal: true

# :nodoc:
module EnvironmentHelper
  module_function

  # This module provides helper methods related to the current environment.
  # It can be used to display the current environment in the UI, such as in page headers.

  # The deployment's own name (prod, preprod, dev), as ops know it, or
  # 'development' on a local machine where it is not set. Not the Sentry
  # environment, which calls preprod 'staging'.
  def environment
    ENV.fetch('SENTRY_DEPLOYMENT', nil).presence || 'development'
  end

  def environment_title
    return if environment.match?(/prod/i)

    "[#{environment}] "
  end

  def environment_label
    return if environment.match?(/prod/i)

    content_tag(:span, class: 'c-page-header__environment') do
      "(#{environment})"
    end
  end
end
