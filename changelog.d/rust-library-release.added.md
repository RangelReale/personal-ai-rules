- `library: true` in `.github/personal-rules.yml` marks a Rust or Go repository as a library: its
  release workflow is `templates/workflows/release-<language>-library.yml`, which checks the tag
  and publishes the GitHub release with the changelog notes and no files, instead of building
  binaries that a library does not have. `check` reports a library still on the binary template
  as `differs`.
