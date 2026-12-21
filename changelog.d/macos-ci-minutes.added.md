- A daily scheduled CI run refreshes the macOS caches on master when code reached it in the last
  26 hours, through `changes.yml`'s new `refresh` input. The CI templates (all but Android) add the
  `schedule` and a manual `refresh` input (`gh workflow run ci.yml -f refresh=true`).
- `/personal-rules:merge-queue` without an argument reports the queue's settings next to the
  recommended ones, and `on` brings an existing queue's settings up to them.
