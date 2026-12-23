- With an integration branch, `cpp-ci.yml` and `rust-ci.yml` save the compiler cache in every run, so that the
  next run of a promotion, after a fix, reads it, and `cpp-release.yml` downloads Qt each time and reads no
  cache. The workflows see the branch in `.github/personal-rules.yml`, so only their version needs raising.
  Without an integration branch nothing changes: only `master` saves caches, and a release reads Qt's. The new
  inputs `save-cache` and `qt-cache` overrule either.
