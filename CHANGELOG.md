# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [2.5.0] - 2026-12-16

**Ops: this release renames the metrics that alert rules and dashboards depend on.**
None of the Ruby rules in `ruby.yml.j2` (APIConnectionError, APIServiceException,
APIStatus, APIRequestFailures, ApplicationInternalError) match ppd from this release,
and panels of the shared "Ruby Application" dashboard that use these metrics go blank
for it. Replacement rules are not part of this release.

### Changed

- **Breaking for alert rules and dashboards:** the API call, request and internal error
  metrics come from the shared `epimetrics_rails` gem (0.1.0.pre.5, on trial), recorded
  from the `upstream_api` events of `data_services_api` 2.2.0.

  | Removed | Use instead |
  |---|---|
  | `api_requests`, `api_status`, `api_connection_failure`, `api_service_exception` | `api_requests_total{upstream,outcome,code}` |
  | `api_response_times` (milliseconds) | `api_request_duration_seconds{upstream,outcome}` |
  | `internal_application_error{message}`, `http_server_exceptions_total` | `app_internal_errors_total{exception,action}` |
  | `http_server_requests_total` | `app_requests_total{action,outcome}` |
  | `http_server_request_duration_seconds` | `app_request_duration_seconds{action,result}` |

  `api_retries_total{upstream,outcome}` and `app_request_queue_seconds` are new. The
  gem's README explains each label value.
- Metrics count every Puma worker. Each worker records into shared files in
  `tmp/prometheus`, so a scrape of any worker reports all of them; before, Prometheus
  read only the one worker its connection stayed with, so expect higher counts.
  `memory_used_mb` and `process_threads` report the largest worker's value, with the
  same names and labels.
- Sentry follows the [Sentry standard](https://github.com/epimorphics/internal/wiki/Sentry):
  it reports only where `SENTRY_DSN` is set. Events from prod, preprod and dev now arrive
  as `production`, `staging` and `development`, with the deployment's name in a `deployment`
  tag, and releases are named `ppd-explorer@<version>`. Tracing and profiling are off.
  Deployments need no change: `entrypoint.sh` translates `SENTRY_API_KEY` and the old
  `SENTRY_ENVIRONMENT` values.

### Fixed

- Data downloads in a format other than HTML, CSV or Turtle (`.json`, `.xml`) get
  406 Not Acceptable instead of a 500. `header=true` applies to CSV only: without
  `.csv`, or with `.ttl`, it no longer gives a 500 (#403).
- A search for text that starts or ends with a non-ASCII character, such as `38¼`
  or `X BRONTË`, gets a 400 that says why, instead of a 500. The Data Services API
  can't search for such text yet and rejects the query; any other rejected query
  is still a 500 (#401, sapi-nt#483).

## [2.4.1] - 2026-12-09

### Changed

- The Docker image is built on Ruby 3.4.13, Alpine 3.25 and Bundler 4.1.0, up
  from Ruby 3.4.12 and Bundler 4.0. Yarn, used only for the Playwright tests,
  is 4.19.0.
- Updated Ruby gems and JavaScript dependencies within their current version
  constraints, including Puma 7.2.4 and `lr_common_styles` 3.1.1 (packaging
  changes only).

### Fixed

- The Alpine version set in the `Dockerfile` now applies. The `Makefile` passed
  an empty `ALPINE_VERSION` build argument, so images were built on whatever
  Alpine release `ruby:<version>-alpine` pointed to at build time.

### Security

- Updated Ruby gems to clear the open Dependabot alerts: `rack` 3.2.9,
  `addressable` 2.10.0, `websocket-driver` 0.9.2, `websocket-extensions`
  0.3.0 and `crass` 1.0.9.
- Updated the build-time JavaScript dependencies `cross-spawn` to 7.1.2 and
  `minimatch` to 11.0.11.

## [2.4.0] - 2026-11-09

**Ops: this release changes metric labels, log fields and response statuses
that alert rules and saved Kibana searches depend on.** The entries marked
**Ops** or **Metric change** below have the details:

- `internal_application_error` has the single label `message`
  (`<Class> in <controller#action>`), and a query the API rejects now counts as
  `ApiQueryRejectedError` [#358](https://github.com/epimorphics/ppd-explorer/issues/358),
  [#371](https://github.com/epimorphics/ppd-explorer/issues/371).
- `api_connection_failure{message}` is the exception class,
  `api_service_exception{message}` is `HTTP <status>` (including `HTTP 200` for a
  response ppd can't use), and `api_requests{result="failure"}` now counts error
  responses [#360](https://github.com/epimorphics/ppd-explorer/issues/360),
  [#387](https://github.com/epimorphics/ppd-explorer/issues/387).
- Request and API log entries change shape and level (`upstream_*` fields,
  numeric `request_time`, API failures at `WARN`)
  [#359](https://github.com/epimorphics/ppd-explorer/issues/359),
  [#369](https://github.com/epimorphics/ppd-explorer/issues/369),
  [#383](https://github.com/epimorphics/ppd-explorer/issues/383).
- API failures return `502`, `503` or `504` instead of `500` or a blank `200`;
  invalid search input returns `400`
  [#360](https://github.com/epimorphics/ppd-explorer/issues/360),
  [#371](https://github.com/epimorphics/ppd-explorer/issues/371),
  [#385](https://github.com/epimorphics/ppd-explorer/issues/385).
- The container won't start without a valid `API_SERVICE_URL`
  [#372](https://github.com/epimorphics/ppd-explorer/issues/372).

### Fixed

- Search parameters that the form can't produce are checked before the Data
  Services API is called, so crawlers and scanners editing the query string no
  longer cause 500s that are reported to Sentry and counted in
  `internal_application_error`. A price that isn't a finite number of zero or
  more, or a date outside 1 January 1995 to the end of next year, is a 400 naming
  the value. Unknown filter values (`ptype`, `nb`, `et`, `tc`) are dropped, and a
  `limit` other than `100`, `1000` or `all` uses the default of `100` instead of
  returning every result
  [#385](https://github.com/epimorphics/ppd-explorer/issues/385).
- Calls to the Data Services API that return rows are now logged as "API returned
  <n> rows for …" with `returned_rows`, as the README said. The API wraps its rows
  in `{"meta": …, "items": […]}`, so the count was never found and every list call
  was logged as "API responded to …"
  [#387](https://github.com/epimorphics/ppd-explorer/issues/387).
- A `200` from the API that isn't the JSON ppd expects, such as a proxy's HTML
  maintenance page, is now a 502 and counted as a failed API call
  (`api_service_exception{message="HTTP 200"}`). It was counted as a successful
  call and then crashed ppd as a 500, reported to Sentry and counted in
  `internal_application_error`
  [#387](https://github.com/epimorphics/ppd-explorer/issues/387).
- A failed Data Services API call is now logged as what happened. A `200` whose
  body could not be parsed, such as one cut off part way, was logged as "API
  returned an error … (status 200)" without the parse error; it is now "API
  response to … could not be read (status 200, …): <parse error>". A 4xx or 5xx is
  logged as "API returned status <status> for …", and both carry a new
  `upstream_response` field with the start of the API's response body, so a
  rejected query says why. **Ops:** saved Kibana searches matching "API returned
  an error" need updating
  [#383](https://github.com/epimorphics/ppd-explorer/issues/383).
- Links and forms generated in production, such as the search form, no longer carry
  a `relative_url_root=%2Fapp%2Fppd` query parameter. Rails does not recognise that
  key in `default_url_options` and appended it to every URL; the `/app/ppd` prefix
  already comes from `config.relative_url_root`
  [#324](https://github.com/epimorphics/ppd-explorer/issues/324).
- The Sentry SDK's own diagnostics now have their own log level, `SENTRY_LOG_LEVEL`
  (default `warn`), instead of following `LOG_LEVEL`. Running the app at `debug` no
  longer fills the log with Sentry's tracing and sampling messages. What is
  reported to Sentry is unchanged
  [#367](https://github.com/epimorphics/ppd-explorer/issues/367).
- Production no longer logs an unstructured `Rendering …` entry for each template
  and layout at `debug`
  [#368](https://github.com/epimorphics/ppd-explorer/issues/368).
- A handled error response such as a `404` or `400` is no longer also logged as an
  exception with a backtrace at `debug`; its completed entry already records the
  status [#370](https://github.com/epimorphics/ppd-explorer/issues/370).
- A failure of the Data Services API was logged and then ignored, so the request
  went on to fail for an unrelated-looking reason, or returned an empty results page
  when all results were requested. It now returns `503` (unreachable), `504` (timed
  out) or `502` (error response) with advice on narrowing the search, and is not
  counted as an internal application error
  [#360](https://github.com/epimorphics/ppd-explorer/issues/360).
- A data download with an invalid search term or date returned a `500` or a blank
  `200`; it now returns `400`. An invalid date or price on the search page now names
  the value that was wrong
  [#358](https://github.com/epimorphics/ppd-explorer/issues/358).
- Made the test suite report errors honestly: the test environment set
  `show_exceptions = false`, which Rails 8 silently treats as `:all`, so exceptions
  were rendered instead of raised. It is now `:none`. Added integration tests for the
  error paths (unmatched path, invalid search term, invalid date, upstream API failure,
  unhandled exception) that assert status as well as body; those that confirm an
  existing defect are skipped with a reference to the issue that fixes it. Also fixed
  an undefined variable in the VCR configuration
  [#357](https://github.com/epimorphics/ppd-explorer/issues/357).

### Changed

- Adopted `data_services_api` 2.1.0. Each attempt at an API call now times out
  after 120 seconds instead of 600, so a call that keeps timing out, with its
  retries, holds a request for about 6 minutes instead of about 30. 120 seconds is
  already where the API's own upstream cuts a query off
  [#387](https://github.com/epimorphics/ppd-explorer/issues/387).
- Adopted the Rails 8.1 framework defaults (`config.load_defaults 8.1`); the app
  previously ran on the oldest default for every setting. Visible effects: unhandled
  exceptions are logged at `ERROR` instead of `FATAL`; `X-XSS-Protection` is now `0`
  and `X-Download-Options` is no longer sent; HTML responses carry a `Link` preload
  header for the stylesheet and scripts; the session cookie is `SameSite=Lax`; and
  YJIT is enabled in production. Also widened the filtered log parameters, removed
  the unused `config/secrets.yml` and `wrap_parameters` initializer, and documented
  the Rails upgrade procedure in the README
  [#356](https://github.com/epimorphics/ppd-explorer/issues/356).
- Replaced `json_rails_logger` with `epilog_rails` 0.3.0 and deleted the hand-rolled
  request logging (`LoggingHelper`, the `around_action` in `ApplicationController`
  and the per-action log calls). Each request is now logged once as a
  `received`/`completed` pair by the framework. **Log format changes:**
  `request_time` is a number of seconds rather than a string, 4xx responses are
  logged at `INFO` rather than `WARN`, `user_agent` and `query_string` are no longer
  logged (the query string remains part of `path`), and Rails' unstructured
  exception and backtrace entry is logged at `DEBUG`
  [#359](https://github.com/epimorphics/ppd-explorer/issues/359).
- Error handling now goes through Rails' `config.exceptions_app` and a new
  `ErrorsController`, replacing a production-only `rescue_from` that swallowed every
  exception and returned a blank `200`. Unhandled exceptions now return a `500` with
  the error page, are reported to Sentry and are counted. Removed the catch-all
  route, the error rendering in `SearchController` and `PpdDataController`, and the
  blanket treatment of `ArgumentError` as a bad request. **Metric change:**
  `internal_application_error` now has the single label `message`, of the form
  `<Class> in <controller#action>`; the `result` and `status` labels are
  removed and the exception's own text is no longer used as a label value
  [#358](https://github.com/epimorphics/ppd-explorer/issues/358).
- Adopted `data_services_api` 2.0.0. Calls to the Data Services API are now logged
  once each by a new `ApiRequestLogSubscriber`, including a `WARN` before each retry
  [#347](https://github.com/epimorphics/ppd-explorer/issues/347); the gem no longer
  logs for itself, which removes its double-encoded entries, and the duplicate
  failure logging in `QueryCommand` and `ApiPrometheusSubscriber` is gone. **Metric
  changes:** the `message` label on `api_connection_failure` is now the exception
  class and on `api_service_exception` is `HTTP <status>`, where both were the
  exception's free text; `api_requests{result="failure"}` now also counts error
  responses from the API, which were previously not counted at all
  [#360](https://github.com/epimorphics/ppd-explorer/issues/360).
- Data Services API log entries now describe the call in `upstream_*` fields, and
  a failed call is logged at `WARN`, so a failed request has one `ERROR`: its
  completed entry. Messages name the call, e.g. `API returned 12 rows for GET
  /landregistry/id/ppd?… (status 200, 0.051s)`. **Ops: log field changes** in API
  entries: `path` → `upstream_path`, `status` → `upstream_status`, `request_time`
  → `upstream_time`, `method` → `upstream_method`; new `upstream_url`,
  `exception` and `retry_count`; connection failures and timeouts no longer log
  a `status` (it was always a made-up `503`); failures are `WARN`, not `ERROR`.
  Saved Kibana searches for API failures need updating
  [#369](https://github.com/epimorphics/ppd-explorer/issues/369).
- The app now refuses to start if `API_SERVICE_URL` is malformed (not an `http` or
  `https` URL with a host), and the container refuses to start if it is unset.
  Previously the app started and every search failed with a 500 that no API log
  entry or metric explained. **Ops:** a deployment with a missing or malformed
  `API_SERVICE_URL` now fails its probes at startup instead of serving errors
  [#372](https://github.com/epimorphics/ppd-explorer/issues/372).
- Error responses from the Data Services API are now given a status by who has
  to act on them, instead of all being a 502. A 5xx is a 503, as when the API
  cannot be reached; a 400 or 422 means ppd built a query the API rejects, so it
  is a 500; a 404 or any other status stays a 502. The 502 page no longer suggests
  narrowing the search. Connection failures, timeouts and API errors other than a
  rejected query are no longer reported to Sentry. **Ops:** a rejected query now
  increments `internal_application_error` (label `ApiQueryRejectedError in
  <controller>#<action>`); an API 5xx now gives the
  request a 503, not a 502
  [#371](https://github.com/epimorphics/ppd-explorer/issues/371).
- Restricted the E2E workflow to pre-production, updated GitHub Actions versions,
  added a warning against concurrent deploys, and consolidated the README environment, credentials and
  observability documentation
  [frontend-backlog#114](https://github.com/epimorphics/frontend-backlog/issues/114).
- Updated Rails to 8.1.4.1 and the other gem dependencies, including
  `prometheus-client` 5.0.0 (drops support for Ruby below 3.3; metric output is
  unchanged) and `nokogiri` 1.19.7.
- Updated `.nvmrc` to Node v26 for local development, and the npm
  dependencies.
- The ESLint config now uses the same rules as hydrology-data-explorer, and the
  Playwright specs follow them. RuboCop 1.92's `Style/DirectiveScope` is applied.

## [2.3.5] - 2026-10-27

### Changed

- Update Ruby to v3.4.12
- Update bundler to v4.0.23
- Update patch versions of gem dependencies
- Update npm dependencies to address CVEs

## [2.3.4] - 2026-07-30

### Fixed

- Fixed `ApiPrometheusSubscriber#connection_failure`/`#service_exception`, which called `Rails.logger.error(message, hash)` with two positional arguments; `Logger#error` only accepts 0-1, so this raised `ArgumentError` on every connection failure or service exception, masking the real underlying error and silently skipping the intended log entry. Both now pass a single structured Hash, which `JsonRailsLogger::JsonFormatter` already supports natively [#348](https://github.com/epimorphics/ppd-explorer/issues/348).
- Rewrote `ApiPrometheusSubscriberTest` to exercise the real `JsonRailsLogger::Logger` instead of a permissive Mocha stub that didn't validate real method behaviour and had locked in the broken call shape as passing [#348](https://github.com/epimorphics/ppd-explorer/issues/348).
- Corrected invalid/inconsistent `autocomplete` tokens on the County, District, and Town search fields to use valid, semantically ordered `address-level` values [#341](https://github.com/epimorphics/ppd-explorer/issues/341).

## [2.3.3] - 2026-07-14

### Added

- Added log-lines to `ApiPrometheusSubscriber` on connection failure and service exception events [#614](https://github.com/epimorphics/ukhpi/issues/614).
- Added an `ApiPrometheusSubscriberTest` [#614](https://github.com/epimorphics/ukhpi/issues/614).

### Changed

-- Adopted `data_services_api` 1.7.0 to pick up per-reason HTTP retry configuration (a longer, more generous retry budget for connection failures, a shorter and more conservative one for timeouts, and `Faraday::ResourceNotFound` no longer retried) [#342](https://github.com/epimorphics/ppd-explorer/issues/342).

## [2.3.2] - 2026-05

### Added

- Added Playwright E2E test infrastructure with search and results specs
- Added ESLint setup with TypeScript configuration
- Added CI workflow for E2E tests and gated publish on passing checks
- Added UK postcode formatting helper and applied it to user preferences
- Added issue templates
- Added test coverage Makefile target
- Added `verify` CI workflow

### Changed

- Expanded README with developer setup instructions
- Updated TypeScript `tsconfig` `moduleResolution` field
- Updated dependencies (minor and patch versions)
- Pinned gem versions and removed unused dependencies

### Fixed

- Fixed Dockerfile to copy `.ruby-version` so gems install correctly
- Fixed `assert_not` availability in minitest spec-style tests
- Excluded vendor code from RuboCop checks
- Resolved RuboCop violations across the codebase

### Removed

- Removed githooks

## [2.3.1] - 2026-04

- Upgraded ruby to version `3.4.9`

## [2.3.0] - 2026-01

### Added

- Enabled Sass source maps for front-end debugging in development
- Added Autoprefixer initialiser for Bootstrap gem compatibility
- Added Popper.js dependency for Bootstrap functionality
- Added `update` Makefile target to check outdated dependencies
- Added cookie banner styling using Bootstrap conventions

### Changed

- Replaced `bootstrap-sass` with `bootstrap` gem for Dart Sass compatibility
  [#309](https://github.com/epimorphics/ppd-explorer/issues/309)
- Modernised stylesheets after Sass migration
- Improved asset compression for smaller bundles
- Updated modals and forms to Bootstrap 5 notation
- Enhanced error page layout and status messages
- Converted form groups to semantic fieldsets for accessibility
- Replaced deprecated `lighten` with `color.adjust` Sass module
- Improved page layout padding and form spacing
- Enhanced action buttons responsiveness
- Streamlined Makefile with inline help
- Cleaned up startup log output
- Resolved open-ended gem versioning warnings by setting explicit minimum
  versions for Faraday and its middleware dependencies.
- Updates Faraday follow_redirects to 0.4.0

### Removed

- Removed `sass-rails` gem and deprecated dependencies
- Removed duplicated search form partial

## [2.2.3] - 2025-11

### Changed

- Updated Ruby on Rails framework to latest version for improved security and
  performance
- Modernised test suite assertions from deprecated spec-style to standard
  Minitest patterns
- Upgraded Selenium WebDriver from 4.1.0 to 4.38.0 for better browser
  compatibility
- Updated multiple dependencies including Puma, Faraday, JSON, and Sentry for
  security fixes
- Improved test framework compatibility and removed legacy assertion helpers
- Adjusted test logging to respect log level and reduce logs displayed unless
  debugging
- Simplified Sentry initialisation to always configure when DSN is available

### Removed

- Removed unused gems: `capybara-selenium`, `webdrivers`, `minitest-vcr`, and
  `minitest-capybara`
- Cleaned up redundant test dependencies and VCR integration setup
- Removed deprecated `to_time_preserves_timezone` configuration for Rails 8.1+
  compatibility

### Fixed

- Resolved MiniTest compatibility issues with Capybara integration
- Fixed deprecated assertion syntax throughout test suite (replaced `assert_not`
  with `refute`)
- Added explicit CSV gem dependency for Ruby 3.4.0 compatibility
- Improved test helper setup and gem loading order
- Updated Sentry logger configuration from `config.logger.level` to `config.sdk_logger.level`

### Security

- Updated dependencies to address security vulnerabilities in linting and
  testing frameworks
- Upgraded core framework dependencies to resolve known security issues
- Refactored Sentry error reporting configuration for SDK v6 compatibility

## [2.2.2] - 2025-08

### Changed

- Updated LR Common Styles gem to continue to address security issues

## [2.2.1] - 2025-08

### Changed

- Adjusted dependencies to new versions including rails
- Updated gems like rexml, jbuilder, and puma
- Modified lockfile to reflect dependency changes
- Modified CSV handling to add newline after headers
- Updated styles for download option layout

### Added

- Added documentation for Git hook automation tasks

## [2.2.0] - 2025-08

### Changed

- Updated several Ruby gems for better security and performance
- Enhanced HTML with clickable footnotes and smooth scrolling
- Refactored Docker run commands to use Makefile targets
- Reorganised Makefile for clearer asset management

### Fixed

- Fixed Rubocop plugin configuration to resolve misconfiguration

## [2.1.0] - 2025-07

### Changed

- Updated the Ruby version from 3.3.5 to 3.4.4 and the Alpine version from 3.20
  to 3.22
- Enhanced Docker setup by incorporating a more organised building process and
  additional dependencies
- Adjusted HTML structure for modal presentation and cleaned up modal-related
  markup

### Added

- Introduced EnvironmentHelper module to standardise environment-specific UI
  display

## [2.0.4] - 2025-06

### Security

- Introduced new method sanitise for HTML input sanitisation and replaced
  occurrences of sanitize with strip_tags in views to prevent potential XSS
  vulnerabilities
  [GH-280](https://github.com/epimorphics/ppd-explorer/issues/280)

### Changed

- Refactored error handling for consistent status processing
- Updated configuration to align comment patterns and quotes use
- Added development gems for improved tooling, adjusted gem strategy

## [2.0.3] - 2025-04

### Changed

- Updated dependencies for enhanced performance and security
- Improved error handling with Sentry integration and clearer logging
- Enhanced semantic meaning in modal footer markup

## [2.0.2] - 2025-03

### Added

- Added `rubocop-rails` plugin to `.rubocop.yml`
- Added logging helper for API requests
- Added ability to set log level config from environment variable
- Added pre-commit and pre-push hooks

### Changed

- Enhanced `Sentry` configuration setup
- Enhanced `load_query_result` with logging
- Enhanced error handling in `save_results` method
- Improved logging level where applicable
- Updated logging methods for better clarity
- Updated Gemfile dependencies
- Updated timezone handling in config
- Updated boot info logging for Rails compatibility
- Updated GitHub workflow versions to v2

### Removed

- Removed sunset google plusone reference

## [2.0.1] - 2024-12

### Fixed

- Updated the error template path to use `Rails.public_path` as well as contain
  the `html` extension to ensure the correct template is rendered
- Improved error metrics reporting to ensure that logging always happens with
  the appropriate severity depending on the exception status while reducing the
  types of errors that can trigger a an error metric and therefore a
  notification in slack
  [GH-149](https://github.com/epimorphics/hmlr-linked-data/issues/149)
- Updated target status level to trigger internal error metrics to 500 status
  codes only in the `search_controller`

### Added

- Added catch for missing `SENTRY_API_KEY` env var to `entrypoint.sh` for docker
  build
- Added `message`, `status`, and `type` arguments to be logged by the
  `json_rails_logger` gem for respective error responses in the
  `search_controller`

## [2.0.0] - 2024-11

### Changed

- Updated all gems by regenerating `Gemfile.lock`
  - Upgraded alpine to `3.20`
  - Upgraded rails to `7.2.2`
  - Upgraded ruby to `3.3.5`

---

## 1.8.0 - 2024-10

- (Dan) Updates ruby version to 2.7.8 and alpine version to 3.16
  [GH-253](https://github.com/epimorphics/ppd-explorer/issues/253)

## 1.7.11 - 2024-10

- (JOn) Cleans up erroneous make commands
- (Jon) Resolves failing tests for summary comparison due to updated copy
- (Jon) Resolves `uninitialized constant SearchController::RoutingError` error

## 1.7.10 - 2024-10

- (Jon) Updated the message reported to the error page while in development mode
  to include the error message and the status code; also configured the helper
  to display the actual rails stack trace in development mode
- (Jon) Added the `log_error` helper to the `render_error_page` helper method in
  the `search_controller` to apply the appropriate log level based on the status
  code
- (Jon) Added `RoutingError` and `MissingTemplate` to the list of exceptions to
  be caught by the `render_error_page` helper method in the `search_controller`
- (Jon) Wrapped the Internal Error Instrumentation in an `unless` block to
  ensure the application does not report internal errors to the Prometheus
  metrics when the error is a 404 or 422 thereby reducing the noise in the Slack
  alerts channel

## 1.7.9 - 2024-09

- (Jon) Updated the application exceptions controller to instrument the
  `ActiveSupport::Notifications` for internal errors
  [GH-244](https://github.com/epimorphics/ppd-explorer/issues/244)
- (Jon) Updated `config/initializers/prometheus.rb` to include the `Middleware
  instrumentation` fix for the 0 memory bug by notifying Action Dispatch
  subscribers on Prometheus initialise
  [GH-244](https://github.com/epimorphics/ppd-explorer/issues/244)
- (Jon) Updated `config/puma.rb` to include metrics plugin and port information
  for the metrics endpoint as environment variable, with default, to enable
  running multiple sibling HMLR apps locally if needed without port conflicts
  [GH-244](https://github.com/epimorphics/ppd-explorer/issues/244)
- (Jon) Updated the `lr_common_styles` gem to the latest 1.9.9 patch release.
- (Jon) Moved all mirrored configuration settings from individual environments
  into the application configuration to reduce the need to manage multiple
  sources of truth
- (Jon) Implemented improved boilerplate metrics integration to offer analysis
  of current application usage stats
- (Jon) Additional metrics from the Puma server to be exposed in the /metrics
  endpoint via the puma-metrics gem
- (Jon) Tweaked the application controller to improve error handling and
  ensuring additional filtering for specific errors completes when able
- (Jon) Reorganised makefile targets alphabetically as well as mirrored other
  improvements from the other applications in the suite
- (Jon) Updated .gitignore file to mirror the current approach in the other HMLR
  apps
- (Jon) Updated .rubocop.yml file with rules to reduce the need to set overrides
  inline
- (Jon) Updated the `lr_common_styles` gem to the latest 1.9.6 patch release.
- (Dan) Fixes the bug search results not displaying
  [232](https://github.com/epimorphics/ppd-explorer/issues/232)
- (Dan) Adds page titles to download page and error page. Improves code dryness
  [220](https://github.com/epimorphics/ppd-explorer/issues/220)
- (Dan) Updates gemfile to use v1.9.5 lr_common_styles
- (Dan) Adds more descriptive page titles
  [220](https://github.com/epimorphics/ppd-explorer/issues/220)
- (Dan) Adds search actions buttons to the top of the page
  [226](https://github.com/epimorphics/ppd-explorer/issues/226)
- (Dan) Increases target size of clickable elements to meet accessibility
  requirments [GH-225](https://github.com/epimorphics/ppd-explorer/issues/225)
- (Dan) updates the search results modal focus flow to meet accessibility
  requirments [GH-216](https://github.com/epimorphics/ppd-explorer/issues/216)
- (Dan) updates the form to meet various accessibility requirments
  [GH-217](https://github.com/epimorphics/ppd-explorer/issues/217)
- (Dan) updates the help modal focus flow to meet accessibility requirments
  [GH-218](https://github.com/epimorphics/ppd-explorer/issues/218)

## 1.7.8 - 2024-09

- (Jon) Updated the type check for the current search terms to only sanitise
  strings and pass other types, i.e. Date, Integer, as is.
  [GH-245](https://github.com/epimorphics/ppd-explorer/issues/245)

## 1.7.7 - 2024-09

- (Jon) Updated search query processing and rendering to santise supplied input
  for HTML output and resolve discovered XSS vulnerability in displayed results
  [GH-236](https://github.com/epimorphics/hmlr-linked-data/issues/236)

## 1.7.6 - 2024-03-08

- (Jon) Updated the application_controller to include an
  `ActionView::MissingTemplate` rescue to ensure the correct 404 template is
  displayed when a template is not found
  [GH-138](https://github.com/epimorphics/hmlr-linked-data/issues/138)

## 1.7.5 - 2023-11-27

- (Jon) Updated the `lr_common_styles` gem to the latest 1.9.3 patch release.

## 1.7.4 - 2023-11-23

- (Jon) Updated the `lr_common_styles` gem to the latest 1.9.2 patch release.
  - Also includes minor patch updates for gems, please see the `Gemfile.lock`
  for details.

## 1.7.3.1 - 2023-07-11

- (Jon) Updated the `app/controllers/application_controller.rb` to include the
  `before_action` for the `change_default_caching_policy` method to ensure the
  default `Cache-Control` header for all requests is set to 5 minutes (300
  seconds).

## 1.7.3 - 2023-06-07

- (Jon) Updated the `json_rails_logger` gem to the latest 1.0.1 patchrelease.
  - Also includes minor patch updates for gems, please see the `Gemfile.lock`
  for details.
- (Jon) Commented out the printing instructions on the help modal dialog
  [GH-191](https://github.com/epimorphics/ppd-explorer/issues/191)
- (Jon) Resolves un-decoded html entities in search term labels

## 1.7.2 - 2023-06-03

- (Jon) Updated the `json_rails_logger` gem to the latest 1.0.0 release.

## 1.7.1 - 2023-03-10

- (Jon) Added the updated configuration for the AWS credential improvements as
  per other readme's; included further info to run the application locally;
  resolved a markdown linting issue with using HTML in markdown.
- (Jon) Refactors the elapsed time calculated for API requests to be resolved as
  microseconds rather than milliseconds. This is to improve the reporting of the
  elapsed time in the system tooling logs.
- (Jon) Minor text changes to the `Gemfile` to include instructions for running
  Epimorphics specific gems locally during the development of those gems.
- (Jon) Updated the production `data_services_api` gem version to be at least
  the current version`~>1.3.3` (this is to cover out of sync release versions)
- (Jon) Updated the production `json_rails_logger` gem version to be at least
  the current version `~>1.3.5` (this is to cover out of sync release versions)
- (Jon) Updated the production `lr_common_styles` gem version to be at least the
  current version `~>1.9.1` (this is to cover out of sync release versions)
- (Jon) Refactored better guards in `entrypoint.sh` to ensure the required env
  vars are set accordingly or deployment will fail noisily.
- (Jon) Refactored the error messages displayed to be semantically formatted as
  well as incorporated ALL lines for the returned message to be held in the
  variable instead of being possibly displayed outside of the intended context.
- (Jon) Refactored the version cadence creation to include a SUFFIX value if
  provided; otherwise no SUFFIX is included in the version number.
- (Jon) Adjusted the processing of error status to use the application template;
  also includes adjustments to not double render the error response.

## 1.7.0 - 2022-04-07

- (Ian) Adopt all of the current Epimorphics best-practice deployment patterns,
  including shared GitHub actions, updated Makefile and Dockerfile, Prometheus
  monitoring, and updated version of Sentry.
- (Ian) Updated the README as part of handover.

## 1.6.1 - 2022-03-22

- (Ian) Switch to using local gems from GitHub Package Registry
- (Ian) Update Prometheus metric to follow local best practice
- (Ian) Ensure Rails and Puma startup messages log as JSON

## 1.6.0 - 2022-01-31

- (Ian) Added Prometheus metrics for observability in production

## 1.5.1 - 2022-01-28

- (Joseph) Change to as SPARQL query redirect url

## 1.5.0 - 2022-01-10

- (Mairead) Update deployment workflow, dockerfile and assisting scripts
- (Mairead) Add locality to search fields
- (Ian) unify `dev` and `dev-infra` branches in 1.5.0 release

## 1.4.4 - 2021-06-25

- (Joseph) Small config change to allow linking to privacy notice.

## 1.4.3 - 2021-04-27

- (Ian) Updated correction to email address (GH-3)

## 1.4.2 - 2020-03-01

- (Ian) Gem update, fix rubocop warnings
- (Ian) Switch from Travis to Github Actions for CI

## 1.4.1 - 2020-09-22 (Ian)

- added accessibility statement

## 1.4.0 - 2020-09-22 (Ian)

- switched from JQuery datePicker component to use browser date input controls

## 1.3.1 - 2020-09-22 (Ian)

- added a skip-to-main-content link for keyboard navigation

## 1.3.0 - 2020-09-20 (Ian)

- A collection of WCAG fixes under GH-117. Pending manual testing, this should
  bring the app into WCAG compliance

## 1.2.2 - 2020-07-06

- Update gem dependencies following CVE warnings

## 1.2.1 - 2020-03-19

- Update some dependent gems to resolve CVE warnings, but keep Rails at version
  5.

## 1.2.0 - 2019-12-17

- Changed minor version number as we've switched to using a separate Sentry
  project for this app.

## 1.1.3 - 2019-12-09

- Add `ActionController::BadRequest` to the list of ignored exceptions for
  Sentry
- Fix method name clash with `ApplicationController.render_error` and
  `SearchController.render_error` leading to Sentry warning

## 2019-11-15

- Updated README
- skipped some tests that are blocking due to chromedriver (see GH-101)
- fix rubocop warnings
- update the log files to write more structured information that will help with
  diagnosing intrusively slow queries (GH-97)

## 2019-07-17

- (Belatedly) added a change log
- Update gem dependencies
