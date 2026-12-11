# frozen_string_literal: true

# The shared metrics: API calls (api_*), requests to ppd (app_request_*) and
# internal_application_error. See the epimetrics_rails README for what each records.
EpimetricsRails.configure do |config|
  # The API ppd calls, named in data_services_api's upstream_api events. Its
  # series exist from boot, so a failure shows as a change in rate, not a new series.
  config.upstreams = ['data-api']
end
