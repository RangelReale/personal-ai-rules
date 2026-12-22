- `cpp-ci.yml` has the input `tests`: `'false'` only builds. With `skip-after-queue: ''`, a push to
  master that the merge queue has tested keeps the compiler caches of every platform fresh without
  running the tests again, for repositories where a cache refreshed once a day falls behind.
