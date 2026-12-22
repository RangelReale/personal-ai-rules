- `changelog-check.yml` no longer mixes a release merged while a pull request was open with the pull
  request's own changes: it could fail one that never touched `CHANGELOG.md`, or miss an edit of it.
