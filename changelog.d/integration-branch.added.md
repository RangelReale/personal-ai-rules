- An integration branch, for repositories that make many small changes: with
  `/personal-rules:integration-branch on`, pull requests go into `next` and test only Linux, and
  `/personal-rules:promote` brings a batch of them to `master` in one tested pull request, when you ask.
  It needs `changes.yml` at this version.
- The pull request labels `ci:<name>`, such as `ci:windows`, `ci:macos` or `ci:ios`, add one platform or
  component to what a pull request tests, in every CI mode.
