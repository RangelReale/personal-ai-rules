- With a merge queue (`merge-queue: true`), a push to master no longer builds macOS (nor the `ios`
  component): the queue built that commit on every platform. Linux and Windows still build there,
  which keeps their caches fresh. `changes.yml`'s new `skip-after-queue` input picks what is left
  out (default `macos ios`; empty builds everything). Repositories without a queue are unchanged.
- The merge queue template builds two pull requests at once instead of three, and waits up to ten
  minutes for a second one so both merge as one push (`min_entries_to_merge` 2). GitHub still builds
  each queued pull request on its own; grouping saves the runs on master after the merge and the
  builds a failure throws away.
- The rules, `/personal-rules:mmp` and the CI templates say when the label `ci:full` is worth its
  cost: it builds macOS, and the merge queue builds every platform anyway, so it is only for a risky
  change in shared code, never added by default or out of caution.
- `cpp-ci.yml` saves its ccache cache from any run on the default branch, not only from pushes.
