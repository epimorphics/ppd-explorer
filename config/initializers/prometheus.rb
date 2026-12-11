# frozen_string_literal: true

# The API call metrics and internal_application_error come from epimetrics_rails
# (config/initializers/epimetrics.rb). These gauges are ppd's own until the gem
# covers them.

# Readings per process. With several Puma workers a scrape reports the largest
# worker's value, as a single process's gauge would.
EpimetricsRails.gauge(
  :memory_used_mb,
  docstring: 'Process memory usage in mb',
  aggregation: :max
)

EpimetricsRails.gauge(
  :process_threads,
  docstring: 'The number of process threads, labelled by status',
  aggregation: :max,
  labels: [:status],
  preset_labels: { status: 'total' }
)

# Middleware instrumentation
# This fixes the 0 memory bug by notifying Action Dispatch subscribers on Prometheus initialise
ActiveSupport::Notifications.instrument('process_middleware.action_dispatch')
