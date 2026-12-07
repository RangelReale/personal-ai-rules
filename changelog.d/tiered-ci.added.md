- Tiered CI is the default: pull requests build on Linux, and every platform runs on master, in the
  merge queue and, with the new release gate (`release-job-ci.yml`), on the tag before a release is
  published.
- `/personal-rules:ci-mode full` tests every platform and component on every run, and
  `/personal-rules:ci-mode tiered` goes back; recorded as `ci-mode` in `.github/personal-rules.yml`.
  The label `ci:full` does it for one pull request.
- `changes.yml` takes `platforms`, the code that only one platform compiles: a pull request that changes
  it also runs that platform, and no other. New outputs `platforms` and `shared`; `go-ci.yml`,
  `rust-ci.yml` and `cpp-ci.yml` take `platforms`.
- `/personal-rules:check` and `add-ci` convert an existing CI to tiered CI, custom workflows included.
