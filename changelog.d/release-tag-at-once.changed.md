- `/personal-rules:release` tags as soon as the version change is merged, also with
  `ci-mode: linux-first`: the release tests every platform on the tag, so the full CI run before it was
  a repeat. It tags that merge commit by its hash, so later merges stay out of the release.
