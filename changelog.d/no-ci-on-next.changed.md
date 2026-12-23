- With an integration branch, pull requests into it run no CI at all: local tests are the only check before
  `/personal-rules:promote`, which tests the batch once. Nothing runs on a push to `master` or daily
  either; a release still tests everything. `ci.yml` needs `branches: [master]` under `pull_request`, and no
  `push` or `schedule`; the ruleset of the branch no longer requires a check.
