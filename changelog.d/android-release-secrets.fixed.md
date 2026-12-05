- `android-release.yml` declares the four `ANDROID_*` signing secrets, and the Android release
  templates pass them by name instead of `secrets: inherit`, which does not reach this repository's
  workflows from a repository of another owner (an organization). `inherit` still works.
