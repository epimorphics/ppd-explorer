# frozen_string_literal: true

prometheus = Prometheus::Client.registry

# The API call metrics and internal_application_error come from epimetrics_rails
# (config/initializers/epimetrics.rb). These gauges are ppd's own until the gem
# covers them.

# Prometheus gauges
prometheus.gauge(
  :memory_used_mb,
  docstring: 'Process memory usage in mb'
)

prometheus.gauge(
  :process_threads,
  docstring: 'The number of process threads, labelled by status',
  labels: [:status],
  preset_labels: { status: 'total' }
)

# Middleware instrumentation
# This fixes the 0 memory bug by notifying Action Dispatch subscribers on Prometheus initialise
ActiveSupport::Notifications.instrument('process_middleware.action_dispatch')
