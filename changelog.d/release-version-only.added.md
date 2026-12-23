- `/personal-rules:release` can release what `master` holds now in a repository with an integration branch: only
  the version change goes there, which builds nothing, and what waits in the integration branch comes
  with a later release. It asks which way to take. `/personal-rules:promote` no longer takes such a
  version change for a promotion.
