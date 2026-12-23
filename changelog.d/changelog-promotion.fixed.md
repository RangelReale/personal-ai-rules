- `changelog-check.yml` no longer refuses a promotion that brings a release along. With an integration branch, a
  fragment can be added and removed between two promotions, and then only the new version in `CHANGELOG.md`
  shows. Raise the workflow's version to get this. Without an integration branch nothing changes.
