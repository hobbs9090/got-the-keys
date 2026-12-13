# Environment Notes

## Contents

- [Documentation index](INDEX.md)
- [Databases](#databases)
- [Key environment variables](#key-environment-variables)
- [Deploy automation settings](#deploy-automation-settings)
- [SEO indexing defaults](#seo-indexing-defaults)
- [Build metadata](#build-metadata)
- [Assets and static files](#assets-and-static-files)
- [Background jobs](#background-jobs)
- [Screenshot tooling](#screenshot-tooling)

This page collects the environment-specific details that do not belong in the README.

## Databases

Local and simple-host posture:

- SQLite is the easiest local/default path

Hosted production posture:

- PostgreSQL is the intended hosted database on Linux-backed deployments

The app documentation should not treat SQLite and PostgreSQL as interchangeable in operations. SQLite is the simple local/shared-host posture; PostgreSQL is the stronger hosted production posture.

## Key Environment Variables

Common runtime variables:

- `SECRET_KEY_BASE`
- `APP_HOST`
- `RAILS_SERVE_STATIC_FILES`
- `RAILS_LOG_LEVEL`
- `ACTIVE_JOB_QUEUE_ADAPTER`
- `PUBLIC_INDEXING_ENABLED`
- `APP_VERSION`
- `APP_BUILD_SHA`
- `APP_BUILD_NUMBER`
- `SENTRY_DSN`
- `SENTRY_ENVIRONMENT`
- `SENTRY_RELEASE`
- `SENTRY_TRACES_SAMPLE_RATE`

Database variables:

- `DATABASE_URL`
- or `DATABASE_NAME`, `DATABASE_HOST`, `DATABASE_PORT`, `DATABASE_USERNAME`, `DATABASE_PASSWORD`

Mail variables when SMTP is enabled:

- `SMTP_ADDRESS`
- `SMTP_PORT`
- `SMTP_DOMAIN`
- `SMTP_USERNAME`
- `SMTP_PASSWORD`
- `SMTP_AUTHENTICATION`
- `SMTP_STARTTLS_AUTO`

Mail delivery fallback:

- `staging` and `production` use SMTP when `SMTP_ADDRESS` is present
- otherwise they fall back to `letter_opener_web`
- previewed emails are stored under `storage/letter_opener`
- admins can inspect fallback mail at `/admin/letter_opener`

Canonical hosted app hosts:

- staging: `staging.gotthekeys.uk`
- production: `gotthekeys.uk`

Sentry monitoring:

- Sentry is enabled only for `staging` and `production`.
- `SENTRY_DSN` is required as a staging and production secret before the app sends events.
- `SENTRY_ENVIRONMENT` is optional; when absent the app uses the deploy target or Rails environment.
- `SENTRY_RELEASE` is optional; when absent the app reports `got-the-keys@<version>+<build-sha>`.
- `SENTRY_TRACES_SAMPLE_RATE` is optional and defaults to `0.05`.
- Sentry sends default PII so request context is useful during incident triage.

## Deploy Automation Settings

GitHub Actions deployment settings are split between secrets and variables.

Repository secrets hold the actual deployment coordinates:

- shared: `DEPLOY_USER`, `DEPLOY_REPO_URL`, optional `DEPLOY_HOST_KEY`, `ACCEPTANCE_REPO_DISPATCH_TOKEN`
- staging: `STAGING_DEPLOY_HOST`, `STAGING_DEPLOY_TO`, `STAGING_DEPLOY_MIRROR_URL`, `STAGING_APP_HOST=staging.gotthekeys.uk`
- production: `PRODUCTION_DEPLOY_HOST`, `PRODUCTION_DEPLOY_TO`, `PRODUCTION_DEPLOY_MIRROR_URL`, `SECRET_KEY_BASE`, `DEVISE_SECRET_KEY`

Repository variables hold only the GitHub environment URL hostnames:

- `STAGING_APP_HOST=staging.gotthekeys.uk`
- `PRODUCTION_APP_HOST` when the production hostname differs from `gotthekeys.uk`

The staging deploy step uses the secret-backed hostname. The production deploy step uses `PRODUCTION_APP_HOST` from repository variables, matching the public hostname shown in the GitHub environment URL.

## SEO Indexing Defaults

Public-page indexing defaults are defined in the Rails environment configs:

- `development`: disabled
- `test`: disabled
- `staging`: disabled
- `production`: enabled

These defaults control both the public-page `<meta name="robots">` tag and the generated `/robots.txt` response.

Deployment override:

- `PUBLIC_INDEXING_ENABLED=true|false`

Compatibility note:

- `ALLOW_INDEXING` is still accepted as a legacy fallback when `PUBLIC_INDEXING_ENABLED` is not present

Important:

- admin pages always stay `noindex, nofollow`
- staging stays non-indexable by default even though it otherwise mirrors production behavior closely

## Build Metadata

The semantic app version lives in:

- `VERSION`

Deploy metadata can also surface:

- build SHA
- build number
- deployed timestamp

This information is written during Capistrano deploys and surfaced in admin/QA diagnostics.

Local development behaves slightly differently:

- on localhost, the footer commit badge and app-version helpers read the current Git SHA at render time when no deploy build number is present
- that means new local commits show up in the footer and `/admin/qa` without restarting the Rails server
- the `+ local` suffix is also based on the current working tree state, so uncommitted changes are reflected live in development

Hosted environments continue to use deploy metadata written at release time rather than recalculating Git state on each request.

## Assets And Static Files

Frontend assets are built through:

```bash
npm run build
```

In hosted environments, make sure:

- assets are precompiled as part of the release flow
- Apache serves `/assets/*` with immutable cache headers
- `RAILS_SERVE_STATIC_FILES=1` is set when Rails should serve static files directly

## Background Jobs

The app uses Active Job and currently keeps a conservative posture around background processing.

Important rule:

- do not treat `:async` as a durable queue backend

Keep long-running or must-not-lose work out of the `:async` assumption unless the deployment has a durable worker backend.

## Screenshot Tooling

README screenshots are captured with:

- `bin/update_readme_homepage_screenshot`

Useful overrides:

- `README_SCREENSHOT_URL`
- `README_SCREENSHOT_PATH`
- `README_SCREENSHOT_WIDTH`
- `README_SCREENSHOT_HEIGHT`

The screenshot is always taken with headless Chrome.

## Read Next

- [Deployment operations](DEPLOYMENT_OPERATIONS.md)
- [Architecture overview](ARCHITECTURE_OVERVIEW.md)
