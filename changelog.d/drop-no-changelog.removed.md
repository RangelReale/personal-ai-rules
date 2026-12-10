- CI no longer fails a pull request that adds no changelog fragment, and the `no-changelog` label
  is gone. `changelog-check.yml` still checks that each fragment has a valid name and is not
  empty, and that `CHANGELOG.md` changes only in a release. Adding a fragment for every change
  that people who use the project would notice stays the rule, for the author to follow.
- **Breaking:** `changelog-check.yml` has no `kind` input any more, and a caller that still passes
  it fails. When a repository moves to this version (`/personal-rules:check` reports each item):
  - `.github/workflows/ci.yml`: raise every `@v…` ref to this version, and delete the `with:` block
    (`kind: ${{ needs.changes.outputs.kind }}`) under the `changelog` job. Keep the `labeled` and
    `unlabeled` pull request types: the label `ci:full` needs them.
  - `changelog.d/README.md`: replace the line about the `no-changelog` label with the one in
    `templates/repo/changelog.d-README.md`.
  - `.github/dependabot.yml`: delete `labels: [no-changelog]` and the comment above it.
  - Optionally delete the label: `gh label delete no-changelog --yes`.
