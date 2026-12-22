"""Writes the caller workflow templates.

Usage: python3 -I scripts/gen-templates.py plugins/personal-rules/templates/workflows
Edit this script, not the generated files; CI fails when they differ.

Outputs:
  ci-<language>.yml, release-<language>.yml    whole workflows for the main language
  release-<language>-library.yml               the release of a library (`library: true` in the
                                               record): no release files, only the notes
  ci-component-<kind>.yml, release-component-<kind>.yml
                                               jobs to add for a component (an Android app, an
                                               iOS port or another platform's port inside a Rust
                                               or Go repository)
  release-job-ci.yml                           job to add to release.yml when the repository has CI
  queue-cleanup.yml                            a whole workflow, for repositories with a merge queue
Placeholders: __RULES_REF__ (v<plugin version>), __RELEASE_ENVIRONMENT__ (release-environment of
the record, possibly empty); in component jobs __NAME__, __PATH__ (its first path), __NATIVE__,
__BUILD__ (the `build` command of an `other` component).
"""
import os
import sys

OUT = sys.argv[1]
REPO = "RangelReale/personal-ai-rules/.github/workflows"
REF = "__RULES_REF__"

# Signing jobs: the secrets ANDROID_* come from the `release-environment` of the record (normally
# `release`) or, when it is empty, from repository secrets. They are passed by name: `secrets:
# inherit` reaches this repository's workflows only from callers of the same owner.
ENVIRONMENT = """      # GitHub environment with the signing secrets ('' = repository secrets).
      environment: '__RELEASE_ENVIRONMENT__'
    secrets:
      ANDROID_KEYSTORE_BASE64: ${{ secrets.ANDROID_KEYSTORE_BASE64 }}
      ANDROID_KEYSTORE_PASSWORD: ${{ secrets.ANDROID_KEYSTORE_PASSWORD }}
      ANDROID_KEY_ALIAS: ${{ secrets.ANDROID_KEY_ALIAS }}
      ANDROID_KEY_PASSWORD: ${{ secrets.ANDROID_KEY_PASSWORD }}
"""

LANGS = {
    # The Go compiler reads the platform from these file names.
    "go": {"version_files": "", "groups": "",
           "platforms": ["windows: *_windows.go *_windows_*.go", "macos: *_darwin.go *_darwin_*.go"],
           "ci_with": """    with:
      full: ${{ needs.changes.outputs.full }}  # all platforms only when it matters
      platforms: ${{ needs.changes.outputs.platforms }}  # and one platform when its own code changed
      # The full matrix: the platforms the project supports. Pull requests run on Linux.
      os: '["ubuntu-26.04", "windows-2025", "macos-26"]'
""", "release_build": f"""  build:
    needs: check
    uses: {REPO}/go-release.yml@{REF}
    with:
      version: ${{{{ needs.check.outputs.version }}}}
      # package: ./cmd/<name>      # the main package, if not the repository root
      # A library has no binaries: set `library: true` in the record (release-go-library.yml).
"""},
    "rust": {"version_files": "Cargo.toml", "groups": "deps: Cargo.lock deny.toml", "platforms": [],
             "ci_with": """    with:
      full: ${{ needs.changes.outputs.full }}  # all platforms only when it matters
      platforms: ${{ needs.changes.outputs.platforms }}  # and one platform when its own code changed
      # The full matrix: the platforms the project supports. Pull requests run on Linux.
      os: '["ubuntu-26.04", "windows-2025", "macos-26"]'
      # cargo deny (needs deny.toml) when the dependencies change.
      deny: ${{ contains(fromJSON(needs.changes.outputs.groups), 'deps') }}
      # linux-packages: libasound2-dev
""", "release_build": f"""  build:
    needs: check
    uses: {REPO}/rust-release.yml@{REF}
    with:
      version: ${{{{ needs.check.outputs.version }}}}
      # bins: <binary names>       # defaults to the repository name
      # A library has no binaries: set `library: true` in the record (release-rust-library.yml).
"""},
    "android": {"version_files": "", "groups": "", "platforms": None, "ci_with": "", "refresh": False, "release_build": f"""  build:
    needs: check
    uses: {REPO}/android-release.yml@{REF}
    with:
      version: ${{{{ needs.check.outputs.version }}}}
{ENVIRONMENT}"""},
    "cpp": {"version_files": "CMakeLists.txt", "groups": "",
            "platforms": ["windows: src/platform/*_windows.*", "macos: src/platform/*_macos.*"],
            "ci_with": """    with:
      full: ${{ needs.changes.outputs.full }}  # all platforms only when it matters
      platforms: ${{ needs.changes.outputs.platforms }}  # and one platform when its own code changed
      # The full matrix is Windows and macOS; set `matrix` (see cpp-ci.yml) to add Linux to it.
      # Without a linux preset, the quick matrix is the Windows build:
      # quick-matrix: '[{"os": "windows-2025", "preset": "windows-ninja", "setup": "pwsh -File scripts/setup.ps1"}]'
""", "release_build": f"""  build:
    needs: check
    uses: {REPO}/cpp-release.yml@{REF}
    with:
      version: ${{{{ needs.check.outputs.version }}}}
"""},
    "generic": {"version_files": "", "groups": "", "platforms": [], "ci_with": None, "release_build": """  # Build the release files here and upload them as artifacts named release-*;
  # publish attaches them. Without files, delete this job and `build` from publish's needs.
  build:
    needs: check
    runs-on: ubuntu-26.04
    steps:
      - uses: actions/checkout@v7
      - run: echo "Build version ${{ needs.check.outputs.version }} into dist/" && mkdir -p dist
      # - uses: actions/upload-artifact@v7
      #   with:
      #     name: release-files
      #     path: dist/*
"""},
}

HEADER = """# Managed by personal-rules ({ref}); /personal-rules:check compares it with the template.
"""

# Tiered CI: an Android component builds on Linux, so it runs on every pull request that changes code
# it shares; the others wait for the full matrix. Their own folder always runs them.
COMPONENT_IF = ("needs.changes.outputs.shared == 'true' || "
                "contains(fromJSON(needs.changes.outputs.components), '__NAME__')")
FULL_COMPONENT_IF = ("(needs.changes.outputs.shared == 'true' && needs.changes.outputs.full == 'true') || "
                     "contains(fromJSON(needs.changes.outputs.components), '__NAME__')")

# Jobs added to ci.yml for a component; add the job name to ci-result's needs and the component to
# the `components` input of `changes`.
CI_COMPONENTS = {
    "android": f"""  # Android component __NAME__ in __PATH__: runs when its folder or the code it shares changed.
  __NAME__:
    needs: changes
    if: {COMPONENT_IF}
    uses: {REPO}/android-ci.yml@{REF}
    with:
      working-directory: __PATH__
      native: __NATIVE__
      # pre-build: >-
      #   cargo ndk -t arm64-v8a -t x86_64 -P 26 -o __PATH__/app/src/main/jniLibs
      #   build -p <ffi crate> --lib --release
""",
    "ios": f"""  # iOS component __NAME__ in __PATH__: an unsigned simulator build with the component's own script,
  # when its folder changed or on a full run (macOS runners are few).
  __NAME__:
    needs: changes
    if: {FULL_COMPONENT_IF}
    runs-on: macos-26
    timeout-minutes: 60
    steps:
      - uses: actions/checkout@v7
      # Set up the main language first, for example:
      # - uses: actions/setup-go@v7
      #   with:
      #     go-version-file: go.mod
      - name: Build
        run: ./__PATH__/build.sh
""",
    "other": f"""  # Component __NAME__ (another platform) in __PATH__: its own build command, without signing.
  # Runs when its paths changed or on a full run. Ubuntu runners have Docker, for a build that runs
  # in a container.
  __NAME__:
    needs: changes
    if: {FULL_COMPONENT_IF}
    runs-on: ubuntu-26.04
    timeout-minutes: 60
    steps:
      - uses: actions/checkout@v7
      - name: Build
        run: __BUILD__
""",
}

# The job added to release.yml when the repository has CI; add it to publish's needs. A pull request
# and a version change do not run the whole matrix, so the release does, before it publishes.
RELEASE_CI = """  # Every platform and component must pass CI before the release is published.
  ci:
    needs: check
    uses: ./.github/workflows/ci.yml
"""

# Jobs added to release.yml for a component; add the job name to publish's needs.
RELEASE_COMPONENTS = {
    "android": f"""  __NAME__:
    needs: check
    uses: {REPO}/android-release.yml@{REF}
    with:
      version: ${{{{ needs.check.outputs.version }}}}
      name: __NAME__
      working-directory: __PATH__
      native: __NATIVE__
      # pre-build: >-
      #   cargo ndk -t arm64-v8a -t x86_64 -P 26 -o __PATH__/app/src/main/jniLibs
      #   build -p <ffi crate> --lib --release
{ENVIRONMENT}""",
    "ios": """  # iOS component __NAME__: signing needs an Apple certificate, so the default is an unsigned
  # build that checks the release still compiles. Upload a release-* artifact to attach a file.
  __NAME__:
    needs: check
    runs-on: macos-26
    timeout-minutes: 60
    steps:
      - uses: actions/checkout@v7
      - name: Build
        env:
          VERSION: ${{ needs.check.outputs.version }}
        run: ./__PATH__/build.sh
""",
    "other": """  # Component __NAME__ (another platform): its build command with the tag's version in VERSION.
  # Upload the package as release-__NAME__ to attach it to the release.
  __NAME__:
    needs: check
    runs-on: ubuntu-26.04
    timeout-minutes: 60
    steps:
      - uses: actions/checkout@v7
      - name: Build
        env:
          VERSION: ${{ needs.check.outputs.version }}
        run: __BUILD__
      # - uses: actions/upload-artifact@v7
      #   with:
      #     name: release-__NAME__
      #     path: <the package, for example dist/*.ipk>
""",
}


def ci(lang, cfg):
    vf = cfg["version_files"]
    refresh = cfg.get("refresh", True)
    lines = []
    if refresh:
        lines.append("      refresh: ${{ github.event_name == 'schedule' || inputs.refresh == true }}")
    if vf:
        lines.append(f"      version-files: {vf}")
    lines += [
        "      # More paths that never need a build (docs, *.md, .claude/, issue templates and editor",
        "      # settings are built in):",
        "      # ignore: site/ tools/dev/ Taskfile.yml",
        "      # Components (see ci-component-*.yml), one per line: <name>: <paths>",
        "      # components: |",
        "      #   android: apps/android",
        "      # Signals for jobs only some files need, one per line: <name>: <paths>",
    ]
    if cfg["groups"]:
        lines += ["      groups: |", f"        {cfg['groups']}"]
    else:
        lines += ["      # groups: |", "      #   assets: assets/"]
    if cfg["platforms"]:
        lines += ["      # Code only one platform compiles: changing it also runs that platform on a pull request.",
                  "      platforms: |"] + [f"        {p}" for p in cfg["platforms"]]
    elif cfg["platforms"] is not None:
        lines += ["      # Code only one platform compiles: changing it also runs that platform on a pull request.",
                  "      # platforms: |", "      #   windows: src/platform/windows.rs src/platform/windows/" if lang == "rust"
                  else "      #   windows: src/windows/"]
    active = [line for line in lines if not line.lstrip().startswith("#")]
    changes_with = ("    with:\n" if active else "    # with:\n") + "\n".join(lines) + "\n"
    if refresh:
        trigger = """  # Once a day, with a merge queue: the macOS build that pushes to master leave to the queue, to keep
  # its caches fresh; it builds nothing when no code reached master since the day before.
  schedule:
    - cron: '23 5 * * *'
  workflow_dispatch:
    inputs:
      refresh:
        description: Only refresh the caches of the platforms pushes after the merge queue skip
        type: boolean
        default: false
"""
        run_name = """  || (github.event_name == 'schedule' || inputs.refresh) && 'Cache refresh'
"""
    else:
        trigger = "  workflow_dispatch:\n"
        run_name = ""
    if cfg["ci_with"] is None:
        build = """  # The project's own checks on Linux; they run only when the main code changed.
  build:
    needs: changes
    if: needs.changes.outputs.main == 'true'
    runs-on: ubuntu-26.04
    steps:
      - uses: actions/checkout@v7
      - run: echo "Replace with the project's build and tests"

  # Every other platform: a job like this one, listed in ci-result's needs. It runs on a full run, and
  # on a pull request that changes that platform's own code.
  # windows:
  #   needs: changes
  #   if: >-
  #     needs.changes.outputs.main == 'true' && (needs.changes.outputs.full == 'true'
  #     || contains(fromJSON(needs.changes.outputs.platforms), 'windows'))
  #   runs-on: windows-2025
  #   steps: [...]
"""
    else:
        build = f"""  build:
    needs: changes
    if: needs.changes.outputs.main == 'true'
    uses: {REPO}/{lang}-ci.yml@{REF}
{cfg['ci_with']}"""
    return HEADER.format(ref=REF) + f"""name: CI

# Pull request runs are titled "PR #<number>: <title>"; an empty run-name keeps GitHub's default.
run-name: >-
  ${{{{ github.event_name == 'pull_request'
  && format('PR #{{0}}: {{1}}', github.event.pull_request.number, github.event.pull_request.title)
{run_name}  || '' }}}}

on:
  push:
    branches: [master]
  # labeled/unlabeled: the label ci:full runs every platform; adding or removing it re-runs CI.
  # Do not add it by default: it builds macOS, which the merge queue builds anyway.
  pull_request:
    types: [opened, synchronize, reopened, labeled, unlabeled]
  # The merge queue's runs, when the repository turns the queue on; they run every platform.
  merge_group:
  # The release runs this workflow on the tag, with every platform, before it publishes.
  workflow_call:
{trigger}
permissions:
  contents: read

# A new push to a pull request cancels its older run; every other run has a group of its own, because
# a group keeps one waiting run and cancels the rest, and the full runs on master must all finish.
concurrency:
  group: ci-${{{{ github.event.pull_request.number || github.run_id }}}}
  cancel-in-progress: ${{{{ github.event_name == 'pull_request' }}}}

jobs:
  # docs, version or code, and which parts changed: docs-only and version-only changes skip builds.
  # Tiered CI: a pull request builds on Linux; the merge queue, releases, pushes to master (without
  # macOS when the merge queue built the commit) and the label ci:full run every platform.
  # `ci-mode: full` in .github/personal-rules.yml runs every platform every time
  # (/personal-rules:ci-mode full). ci:full costs macOS minutes, and the queue runs every platform
  # anyway: only for a risky change in shared code.
  # The variable CI_PAUSED, "on" for the repository or its organization, pauses CI
  # (/personal-rules:ci-pause): this job is skipped, and with it every other, so no runner starts and
  # CI result, skipped too, lets the merge through. A release's tag and a run by hand test as always.
  changes:
    if: vars.CI_PAUSED != 'on' || github.ref_type == 'tag' || github.event_name == 'workflow_dispatch'
    uses: {REPO}/changes.yml@{REF}
{changes_with}
{build}
  # Fragments in changelog.d/; passes when the repository keeps none.
  changelog:
    needs: changes
    if: github.event_name == 'pull_request'
    uses: {REPO}/changelog-check.yml@{REF}

  # The only check branch protection requires. Skipped jobs pass, so jobs can be added without
  # touching the protection: list every other job in needs. Skipped itself only when CI is paused.
  ci-result:
    name: CI result
    needs: [changes, build, changelog]
    if: always() && needs.changes.result != 'skipped'
    runs-on: ubuntu-26.04
    timeout-minutes: 5
    steps:
      - env:
          RESULTS: ${{{{ join(needs.*.result, ' ') }}}}
        run: |
          echo "Results: $RESULTS"
          for result in $RESULTS; do
            case "$result" in success | skipped) ;; *) exit 1 ;; esac
          done
"""


# Languages whose repository may be a library: a release without files (`library: true`).
LIBRARY_LANGS = ["go", "rust"]


def release(lang, cfg, library=False):
    vf = cfg["version_files"]
    check_with = "    with:\n      version-files: " + vf + "\n" if vf else ""
    if library:
        what = """# Pushing a tag vX.Y.Z (or vX.Y.Z-rc.N, a prerelease) checks it and publishes the GitHub release of
# a library: the changelog section as notes, no files (users build from the tag). To redo a failed
# run, re-run its failed jobs."""
        build = ""
        needs = "[check]"
        assets = "      assets: false\n"
    else:
        what = """# Pushing a tag vX.Y.Z (or vX.Y.Z-rc.N, a prerelease) checks it, builds the release files and
# publishes the GitHub release. To redo a failed run, re-run its failed jobs."""
        build = cfg["release_build"]
        needs = "[check, build]"
        assets = ""
    return HEADER.format(ref=REF) + f"""name: Release

{what}
run-name: Release ${{{{ github.ref_name }}}}

on:
  push:
    tags: ['v[0-9]*.[0-9]*.[0-9]*']

permissions:
  contents: read

concurrency:
  group: release-${{{{ github.ref_name }}}}
  cancel-in-progress: false

jobs:
  check:
    uses: {REPO}/release-check.yml@{REF}
{check_with}
{build}
  # Component release jobs (see release-component-*.yml) go here; add each to publish's needs.

  publish:
    needs: {needs}
    permissions:
      contents: write
    uses: {REPO}/release-publish.yml@{REF}
    with:
      tag: ${{{{ needs.check.outputs.tag }}}}
      version: ${{{{ needs.check.outputs.version }}}}
      prerelease: ${{{{ needs.check.outputs.prerelease }}}}
{assets}"""


QUEUE_CLEANUP = r'''name: Queue cleanup

# Cancels the merge queue's abandoned runs. When a pull request fails in the queue, GitHub tests the
# ones behind it again on new branches and deletes the old branches, but lets their runs go on.
# Those new branches are what starts this workflow: GitHub has no event for a deleted one.
on:
  merge_group:
  workflow_dispatch:

permissions:
  actions: write
  contents: read

concurrency:
  group: queue-cleanup
  cancel-in-progress: false

jobs:
  cancel:
    name: Cancel abandoned runs
    if: vars.CI_PAUSED != 'on' || github.event_name == 'workflow_dispatch'  # paused: no runs to cancel
    runs-on: ubuntu-26.04
    timeout-minutes: 5
    steps:
      - env:
          GH_TOKEN: ${{ github.token }}
          GH_REPO: ${{ github.repository }}
          PASSES: 3  # the old branches may go a moment after the new ones come
          PAUSE: 15
        run: |
          set -euo pipefail
          for ((pass = 1; pass <= PASSES; pass++)); do
            if [ "$pass" -gt 1 ]; then sleep "$PAUSE"; fi
            # The runs first: a run listed here had its branch before the branches are listed.
            runs=$(gh api "repos/$GH_REPO/actions/runs?event=merge_group&per_page=100" \
              --jq '.workflow_runs[] | select(.status != "completed") | "\(.id) \(.head_branch)"')
            branches=$(gh api --paginate "repos/$GH_REPO/git/matching-refs/heads/gh-readonly-queue/" \
              --jq '.[].ref | ltrimstr("refs/heads/")')
            while read -r id branch; do
              case "$branch" in gh-readonly-queue/*) ;; *) continue ;; esac
              if grep -qxF -- "$branch" <<< "$branches"; then continue; fi
              # It may have ended meanwhile, which is as good.
              if gh api --silent -X POST "repos/$GH_REPO/actions/runs/$id/cancel"; then
                echo "cancelled $id ($branch)"
              else
                echo "not cancelled: $id ($branch)"
              fi
            done <<< "$runs"
          done
'''


def write(name, text):
    with open(os.path.join(OUT, name), "w", newline="\n") as f:
        f.write(text.replace("\n\n\n", "\n\n"))


os.makedirs(OUT, exist_ok=True)
for lang, cfg in LANGS.items():
    write(f"ci-{lang}.yml", ci(lang, cfg))
    write(f"release-{lang}.yml", release(lang, cfg))
    if lang in LIBRARY_LANGS:
        write(f"release-{lang}-library.yml", release(lang, cfg, library=True))
for kind, text in CI_COMPONENTS.items():
    write(f"ci-component-{kind}.yml", "# Jobs to add to ci.yml for a component; see the header of ci-<language>.yml.\n" + text)
for kind, text in RELEASE_COMPONENTS.items():
    write(f"release-component-{kind}.yml", "# Jobs to add to release.yml for a component.\n" + text)
write("release-job-ci.yml", "# Job to add to release.yml when the repository has CI.\n" + RELEASE_CI)
write("queue-cleanup.yml", QUEUE_CLEANUP)
print("written")
