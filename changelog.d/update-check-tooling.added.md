- `/personal-rules:add-update-check` sets up the `update-check` feature: `update.json` on every
  release, with `update-assets` worked out from the last release's files, and the client in each
  app. `reference/features.md` now gives the client's rules (once a day, the last manifest kept,
  semver with prereleases, one notice per version, a setting to turn it off, silent failures), and
  `check` audits the apps against them.
- `update-manifest.yml` attaches `update.json` to a release that the project's own job published,
  for releases in `custom`.
- `release-publish.yml` takes `generated-notes: append`, which puts GitHub's list of merged pull
  requests after the changelog section. The default, `fallback`, keeps today's notes.
