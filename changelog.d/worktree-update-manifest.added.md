- `release-publish.yml` can attach `update.json` to a release (`update-manifest: true`): the
  version, the changelog notes and one download per platform, with its sha256, for apps that check
  for a newer version at `releases/latest/download/update.json`. `update-assets` picks the files
  when the guess from the file names is wrong. The schema is
  `reference/update-manifest.schema.json`.
- New opt-in feature `update-check` in `.github/personal-rules.yml`, which `check` audits.
