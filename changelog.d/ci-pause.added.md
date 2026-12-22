- `/personal-rules:ci-pause on|off [org | repository ...]` pauses CI with the Actions variable
  `CI_PAUSED`, for some repositories or a whole organization. No runner starts, so it works with no
  minutes left; pull requests and the merge queue go on, and a release still tests everything. Sessions
  are told at their start and test everything they can locally, Linux in Docker included. A repository
  obeys once `/personal-rules:check ci` has added the condition to its `ci.yml`.
