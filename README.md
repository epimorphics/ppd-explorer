# Price Paid Data (PPD) Explorer

This is the HM Land Registry [PPD Explorer](http://landregistry.data.gov.uk/app/ppd),
a web application that allows users to search and explore Price Paid linked-data for
England and Wales.

Please see the other repositories in the [HM Land Registry Open
Data](https://github.com/epimorphics/hmlr-linked-data/) project for more details.

For more information about this project visit [the
wiki](https://github.com/epimorphics/ppd-explorer/wiki).

## Contents

- [Tech stack](#tech-stack)
- [Developer setup](#developer-setup)
- [Data API](#data-api)
- [Running locally](#running-locally)
- [Testing](#testing)
- [E2E testing](#e2e-testing)
- [Linting](#linting)
- [Building and publishing](#building-and-publishing)
- [Releases](#releases)
- [Environments](#environments)
- [Observability](#observability)
- [Dependency maintenance](#dependency-maintenance)

## Tech stack

| Layer | Technology |
|---|---|
| Backend | Ruby on Rails 8.1, served via Puma |
| Assets | Sprockets asset pipeline + Dart Sass |
| Templates | HAML |
| Data | SPARQL endpoint queried via the `data_services_api` gem |
| Error tracking | Sentry |
| Logging | Structured JSON via the `epilog_rails` gem |
| Metrics | Prometheus (`epimetrics_rails`, `prometheus-client`, `puma-metrics`) |
| E2E testing | Node 26 + Yarn 4 + Playwright (Chromium) |

This is a server-rendered Rails application with no Node.js build tooling — there is
no Vite and no Webpack. Node is present **only** to run Playwright E2E automations;
it plays no part in the application build or asset pipeline.

## Developer setup

### 1. Install Ruby

Use [rbenv](https://github.com/rbenv/rbenv) or [asdf](https://asdf-vm.com) to install
the version pinned in `.ruby-version` (currently `3.4.9`).

With rbenv:

```bash
rbenv install        # reads .ruby-version automatically
gem install bundler
```

### 2. Authenticate with the private gem registry

The `data_services_api`, `epilog_rails`, `epimetrics_rails`, and `lr_common_styles`
gems are hosted on the Epimorphics GitHub Package Registry. You need a GitHub
Personal Access Token with the `read:packages` scope.

Configure Bundler with your token:

```bash
./bin/bundle config set --local rubygems.pkg.github.com epimorphics:<your-token>
```

### 3. Install dependencies

```bash
./bin/bundle install
```

No Node or Yarn installation is required to run or build the application. Node is
only needed if you intend to run Playwright E2E tests — see [E2E testing](#e2e-testing).

### 4. Environment variables

`.env.development` contains sensible defaults for local development and is checked
in — no copying required. The app will start without any further configuration.

To override a value, create `.env.local` and set it there — Rails loads `.env.local`
first and falls back to `.env.development`. `.env.local` is gitignored.

| Variable | Default | Purpose |
|---|---|---|
| `API_SERVICE_URL` | `http://localhost:8888` | Backing SPARQL/data API. Must be an `http` or `https` URL with a host, or the app won't start; the container won't start without it |
| `PORT` | `3001` | Rails server port |
| `METRICS_PORT` | `9394` | Prometheus metrics port |
| `SENTRY_DSN` | — | Sentry reports errors only when this is set; leave it unset locally and in CI. See the wiki's [Sentry](https://github.com/epimorphics/internal/wiki/Sentry) page |
| `SENTRY_ENVIRONMENT` | — | Required with a DSN: `production`, `staging` or `development`. The app won't start with any other value |
| `SENTRY_DEPLOYMENT` | — | Required with a DSN: the deployment's own name (`prod`, `preprod`, `dev`), sent to Sentry as the `deployment` tag. Also names the deployment in the page title outside production, or `development` when unset |
| `SENTRY_LOG_LEVEL` | `warn` | Verbosity of the Sentry SDK's own diagnostics, independent of `LOG_LEVEL`. Raise to `debug` to see why an event was or was not sent |

Deployments that set the older `SENTRY_API_KEY` (the DSN) and the deployment's name in
`SENTRY_ENVIRONMENT` keep working unchanged: `entrypoint.sh` translates them to the
variables above before Rails starts. `SENTRY_ENABLED`, `SENTRY_BAND` and
`SENTRY_HOSTNAME` are no longer read.

## Data API

The app queries a backing data API at `API_SERVICE_URL` (default
`http://localhost:8888`). To run it locally, install Maven and follow the
instructions in the
[lr-data-api](https://github.com/epimorphics/lr-data-api) repository, ensuring
it listens on port `8888`.

## Running locally

```bash
./bin/rails server -p 3001
```

The app is served on port 3001 by default and expects a data API at `API_SERVICE_URL`
(see `.env.development`).

## Testing

```bash
./bin/rails test
```

Tests use VCR cassettes under `test/vcr_cassettes/`. To discard cassettes and force
live HTTP calls on the next run:

```bash
rm test/vcr_cassettes/*
```

View the coverage report after a test run:

```bash
open coverage/index.html
```

## E2E testing

Playwright is used for end-to-end browser automation. Node is required only for this:
it is not used in the application build.

**Prerequisites:** Node 26 via [nvm](https://github.com/nvm-sh/nvm):

```bash
nvm install   # reads .nvmrc automatically
nvm use
```

**Install dependencies** (yarn resolves from `.yarn/releases/yarn-4.14.1.cjs` via
`yarnPath` in `.yarnrc.yml` — no separate corepack step needed):

```bash
yarn install
```

**Run against the local server** (starts Rails automatically on port 3001):

```bash
yarn test:e2e
```

**Interactive UI mode:**

```bash
yarn test:e2e:ui
```

**Open the last HTML report:**

```bash
yarn test:e2e:report
```

### Running against a deployed environment

Set `E2E_BASE_URL` to any URL from [Environments](#environments). For
pre-production, also pass the Basic Auth [credentials](#credentials):

```bash
E2E_BASE_URL=https://hmlr-preprod-pres.epimorphics.net/app/ppd/ \
E2E_USERNAME=user \
E2E_PASSWORD=secret \
yarn test:e2e
```

### In CI

The **E2E Tests** workflow (`.github/workflows/e2e.yml`) is manual only: run it
from **Actions > E2E Tests > Run workflow**. It always targets pre-production.
The dev hosts are too small to complete some of the large queries the suite
makes, so runs against dev fail for reasons unrelated to the code.

## Linting

```bash
./bin/bundle exec rubocop -a    # Ruby — auto-corrects safe offences
```

**JavaScript (Playwright tests):**

```bash
yarn lint          # ESLint — check Playwright config and test files
yarn lint:fix      # ESLint — auto-fix safe offences
```

There is no HAML linting.

## Building and publishing

> [!WARNING]
> Do not trigger deployments concurrently. ukhpi, ppd-explorer,
> standard-reports-ui and lr-landing all deploy to the same hosts with the
> same Ansible playbook, and nothing stops two deploys from overlapping. Before
> pushing to `dev`, `preprod` or `prod`, check the Actions tab of all four
> repositories and wait for any deploy in progress to finish.

The `Makefile` is scoped to the Docker image build and publish pipeline.

```bash
make image     # Build the Docker image (requires GitHub token configured)
make publish   # Push to AWS ECR
make vars      # Print all build variables
make tag       # Print the computed image tag
make version   # Print the application version
```

Variables can be overridden on the command line, e.g.:

```bash
STAGE=preprod make publish
```

Branch-to-environment mapping is defined in `deployment.yaml`. CI runs
`publish` and `deploy` automatically on push via
`.github/workflows/publish-deploy.yml`.

## Releases

Releases follow the [Frontend Release Process](https://github.com/epimorphics/internal/wiki/Release-Process-Frontend).

The canonical version file is `app/lib/version.rb`. The changelog is maintained in `CHANGELOG.md`.

Environment branches are kept as strict fast-forward pointers to tagged commits on `dev`. URLs for each environment are listed under [Environments](#environments).

## Environments

| Branch | Environment | URL | Basic Auth |
|--------|-------------|-----|------------|
| `dev` | Dev | https://hmlr-dev-pres.epimorphics.net/app/ppd/ | No |
| `preprod` | Pre-production | https://hmlr-preprod-pres.epimorphics.net/app/ppd/ | Yes |
| `prod` | Production | https://landregistry.data.gov.uk/app/ppd/ | No |

Pushing to an environment branch builds, publishes and deploys to that
environment (see [Building and publishing](#building-and-publishing)).

### Credentials

Pre-production is protected by HTTP Basic Auth. The credentials are not stored
in this repository: ask Ops for them. The E2E workflow reads the same
credentials from the `E2E_USERNAME` and `E2E_PASSWORD` repository secrets.

## Observability

Metrics for the presentation hosts of all HMLR apps are in
[Grafana](https://grafana-hmlr.epimorphics.net/). Use it to see how each
environment has behaved over time and to line up a problem with when it
started. Ask Ops for access.

### Logging

Logs are single-line JSON on stdout, formatted by
[`epilog_rails`](https://github.com/epimorphics/epilog-rails) to the
[logging standard](https://github.com/epimorphics/internal/wiki/Logging-Standard).
The gem logs every request itself, so controllers and models must not: each
request produces one `received` entry and one `completed` entry (or `error` for a
5xx), sharing a `request_id` and carrying `method`, `path`, `status` and
`request_time` in seconds.

To log something else, pass `Rails.logger` a string or a Hash with a `message`
key. Never pass it `JSON.generate(...)` or `to_json`: the formatter encodes the
entry, so pre-encoded text ends up as JSON inside the `message` string.

In the test environment logs go to `log/test.log`, not stdout.

Calls to the Data Services API are logged by `ApiRequestLogSubscriber`, from the
events the `data_services_api` gem emits: one entry when a call is made, one when
it returns, a `WARN` before each retry, and a `WARN` if it fails. Models and
controllers must not log API calls themselves.

A call that returns rows is logged as `API returned <n> rows for GET …`, with the
count in `returned_rows`, taken from the `items` the API wrapped them in. A
response with no rows to count, such as an explain query, is logged as `API
responded to GET …` without `returned_rows`.

API log entries describe the call to the API in `upstream_*` fields
(`upstream_url`, `upstream_method`, `upstream_path`, `upstream_status`,
`upstream_time` in seconds), so `status`, `path` and `request_time` always describe
the incoming request. A failure is a `WARN` because the subscriber can't know
whether the request will recover: when the request fails as a result, its
completed entry is the one `ERROR`. A connection failure or timeout has no
`upstream_status`, since no response arrived.

A failure where the API did respond says what kind of failure it was. A 4xx or 5xx
is logged as `API returned status <status> for …`. Any other response the gem could
not use is logged as `API response to … could not be read (status 200, …): <reason>`:
a `200` whose body was cut off part way, isn't JSON (such as a proxy's HTML
maintenance page), or is JSON without an `items` array. Both carry
`upstream_response`, the first 500 characters of the API's response body (a JSON
body with its whitespace removed), so a rejected query says why it was rejected.

The request id is sent to the API as `X-Request-Id`. To follow one request through
ppd-explorer and the Data Services API, search Kibana for its `log_request_id`.

### Error handling

Controllers do not rescue errors or render error pages. An exception propagates
to Rails, which maps it to a status and renders the page through
`ErrorsController` (`config.exceptions_app` in `config/application.rb`):

- An unmatched path is a 404.
- A `MalformedSearchError` (a search term, date or price that cannot be used) is a
  400, and its message is shown on the page. A price must be a finite number, zero
  or more, and a date must fall between 1 January 1995, when Price Paid Data
  starts, and the end of next year. Values the form can't produce are checked
  before anything is sent to the API. An unknown filter value (such as
  `ptype[]=detached`) is dropped, and a `limit` other than `100`, `1000` or `all`
  uses the default of `100`. To make another error a deliberate
  status, give it its own exception class and register it in
  `config.action_dispatch.rescue_responses`.
- A failure of the Data Services API is given a status by who has to act on it.
  Connection failures and timeouts propagate from the `data_services_api` gem: 503
  if it cannot be reached, 504 if it does not answer in time. An error response is
  re-raised by `DataService#call_api` as an `ApiError` subclass: 503 for a 5xx
  (`ApiUnavailableError`), 502 for a 404, any other status, or a `200` whose body
  can't be used (`ApiBadResponseError`). These are counted by the `api_*` metrics
  below and not reported to Sentry. The 503 and 504 pages advise the user to narrow
  the search.
- A 400 or 422 from the API (`ApiQueryRejectedError`) means ppd built a query the
  API rejects. That is a bug here, so it is a 500 like any other.
- Anything else is a 500. It is reported to Sentry and increments the
  `app_internal_errors_total` metric.

HTML requests get the error page; CSV and Turtle requests get the status text as
plain text. In development Rails shows its debug page instead.

Tests run with `show_exceptions = :none`, so an unexpected exception fails the test
with a backtrace. Tests of the error pages themselves call `render_error_pages`
(see `test/integration/error_handling_test.rb`) and must assert on the status as
well as the body.

### Metrics

`/metrics` is served by the Prometheus middleware. Alert rules are kept by Ops, not
in this repository, so a change to a metric's name or labels must be agreed with
them for the same deploy.

Label values are bounded: they never contain an exception's own message, which can
carry user input or a URL and would create a new time series per value.

The API call and request metrics come from the shared
[`epimetrics_rails`](https://github.com/epimorphics/epimetrics-rails) gem, configured
in `config/initializers/epimetrics.rb`. It records them from the `upstream_api`
events that `data_services_api` (2.2.0 and later) sends, so the names and labels are
the same in every app that uses the gem. See its README for what each label value
means.

| Metric | Labels | Counts |
|---|---|---|
| `api_requests_total` | `upstream` (`data-api`), `outcome`, `code` | Every Data Services API call, once, after retries |
| `api_request_duration_seconds` | `upstream`, `outcome` | The same calls, by duration (histogram) |
| `api_retries_total` | `upstream`, `outcome` | Retries of a call that got no response |
| `app_requests_total` | `action`, e.g. `search#index`, and `outcome` | Requests to ppd |
| `app_request_duration_seconds` | `action`, `result` | The same requests, by duration (histogram) |
| `app_request_queue_seconds` | none | Time waiting for a Puma thread, when nginx sends `X-Request-Start` |
| `app_internal_errors_total` | `exception`, e.g. `NoMethodError`, and `action`, e.g. `search#index` | Responses with status 500 |

prometheus-client's `http_server_*` request metrics are not recorded: the
`app_request_*` metrics replace them, with `action` in place of the raw `path`.

`memory_used_mb` and `process_threads` are ppd's own, in
`config/initializers/prometheus.rb`.

`test/integration/api_failure_test.rb` checks that each kind of API failure is
counted. If a gem upgrade stopped the events reaching `epimetrics_rails`, the
metrics would stop without any error, so keep it passing.

## Dependency maintenance

```bash
./bin/bundle update --patch              # Update all gems to latest patch version
./bin/bundle outdated --only-explicit    # Check for outdated gems
```

### Upgrading Rails

Bumping the `rails` gem is not enough: a new Rails version only changes behaviour
once the app opts in to that version's framework defaults. On every Rails upgrade
(minor or major):

1. Run `./bin/rails app:update` and review each proposed change with `git diff`.
   Keep what is relevant and restore anything that overwrites app-specific
   configuration (most of `config/` and `bin/`).
2. Turn on the new defaults a few at a time in the generated
   `config/initializers/new_framework_defaults_X_Y.rb`, running the tests and
   comparing response headers (`curl -I`) as you go.
3. When they are all on, set `config.load_defaults X.Y` in `config/application.rb`
   and delete the initializer.
