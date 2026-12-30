- `release-publish.yml` and `update-manifest.yml` add an optional `package`, the Android package
  name, to each `.apk` entry of `assets` in `update.json`. When it cannot be read, the release
  warns and leaves it out.
