- An entry of `cpp-ci.yml`'s `matrix` may name its ccache cache with `cache`, so that a larger Linux
  runner shares the cache that the standard one saves. On Windows the two cannot share one, as they
  keep the repository on different drives.
