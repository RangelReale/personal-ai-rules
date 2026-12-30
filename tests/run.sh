#!/usr/bin/env bash
# Tests the shell logic inside the reusable workflows and the changelog tool.
# Usage: tests/run.sh   (from the repository root; needs bash, git, awk, jq)
set -uo pipefail
root=$(pwd)
W="$root/.github/workflows"
CL="$root/plugins/personal-rules/scripts/changelog.sh"
fails=0
pass() { echo "ok   $1"; }
fail() { echo "FAIL $1: $2"; fails=$((fails + 1)); }
expect() { if [ "$2" = "$3" ]; then pass "$1"; else fail "$1" "got '$2', want '$3'"; fi; }
joined_lines() { paste -sd' ' - ; }
# Changes files in place: $1 the sed script, then the files. GNU and macOS sed share only `-i` with a suffix.
edit() { local script=$1 file; shift; sed -i.edited "$script" "$@" && for file; do rm "$file.edited"; done; }

# The body of the `run: |` block of the step whose line matches $2, in workflow $1.
step_script() {
  awk -v pat="$2" '
    index($0, pat) { found = 1 }
    found && /run: \|/ { inrun = 1; next }
    inrun && /[^ ]/ && !/^          / { exit }
    inrun { print }
  ' "$1" | sed 's/^          //'
}

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# --- release-check.yml: manifests hold the tag's version
step_script "$W/release-check.yml" "name: Manifests hold" > "$tmp/manifest.sh"
mkdir "$tmp/m" && cd "$tmp/m" || exit 1
printf '[workspace]\nmembers = ["a"]\n\n[workspace.package]\nversion = "1.2.0-rc.1"\n' > Cargo.toml
printf 'project(app\n  VERSION 1.2.0\n  LANGUAGES CXX)\n' > CMakeLists.txt
echo '{"version":"1.2.0-rc.1"}' > plugin.json
echo 1.2.0-rc.1 > VERSION
VERSION=1.2.0-rc.1 CORE=1.2.0 VERSION_FILES=$'Cargo.toml\n CMakeLists.txt\nplugin.json\nVERSION' \
  bash "$tmp/manifest.sh" > /dev/null
expect "manifests match" "$?" 0
VERSION=1.3.0 CORE=1.3.0 VERSION_FILES=$'Cargo.toml' bash "$tmp/manifest.sh" > /dev/null
expect "manifest mismatch fails" "$?" 1
VERSION=1.2.0 CORE=1.2.0 VERSION_FILES=$'missing.toml' bash "$tmp/manifest.sh" > /dev/null
expect "missing manifest fails" "$?" 1
printf '[package]\nname = "x"\nversion = "0.4.1"\n\n[dependencies]\nfoo = { version = "1" }\n' > Cargo.toml
VERSION=0.4.1 CORE=0.4.1 VERSION_FILES=Cargo.toml bash "$tmp/manifest.sh" > /dev/null
expect "package version" "$?" 0

# --- changes.yml: docs / version / code
step_script "$W/changes.yml" "- id: classify" > "$tmp/classify.sh"
mkdir "$tmp/c" && cd "$tmp/c" || exit 1
git init -q -b master
git config user.email test@example.com
git config user.name test
git config core.autocrlf false
printf '[workspace.package]\nversion = "1.0.0"\nrust-version = "1.90"\n\n[workspace.dependencies]\nserde = { version = "1" }\n' > Cargo.toml
printf '[[package]]\nname = "a"\nversion = "1.0.0"\n\n[[package]]\nname = "dep"\nversion = "0.4.1"\n' > Cargo.lock
mkdir -p src changelog.d docs apps/android plugins/p
echo code > src/main.rs
echo app > apps/android/build.gradle.kts
echo skill > plugins/p/SKILL.md
echo "# Changelog" > CHANGELOG.md
echo "- x" > changelog.d/x.added.md
git add -A && git commit -qm base
base=$(git rev-parse HEAD)
# Prints "<kind> <main> <components>", or the outputs named in $OUT (a sed alternation).
classify() {
  EVENT=${EVENT:-pull_request} PR_BASE=$base LABELS=${LABELS:-[]} BEFORE=${BEFORE:-} VERSION_FILES=$'Cargo.toml\n' \
    PATH_COMPONENTS=$'android: apps/android\nios: ports/ios\nweb: web/*.ts' CODE_PATHS=plugins/ \
    PATH_PLATFORMS=$'windows: *_windows.rs src/win/\nmacos: src/apple/\nios: src/apple/' FULL_LABEL=${FULL_LABEL:-false} \
    SKIP_AFTER_QUEUE=${SKIP_AFTER_QUEUE-macos ios} REFRESH=${REFRESH:-false} \
    IGNORE='site/ Taskfile.yml' PATH_GROUPS=$'deps: Cargo.lock deny.toml\nassets: assets/' FULL_PATHS='' \
    DEFAULT_BRANCH=master GITHUB_REF=${GITHUB_REF:-refs/pull/1/merge} GITHUB_OUTPUT=/dev/stdout \
    bash "$tmp/classify.sh" | sed -nE "s/^(${OUT:-kind|main|components})=//p" | tr '\n' ' ' | sed 's/ $//'
  git reset -q --hard "$base"
}
echo doc > docs/a.md && echo r > README.md && git add -A && git commit -qm d
expect "docs only" "$(classify)" 'docs false []'
edit 's/"1.0.0"/"1.1.0"/' Cargo.toml Cargo.lock && git rm -q changelog.d/x.added.md
echo "## [1.1.0]" >> CHANGELOG.md && git add -A && git commit -qm v
expect "version only" "$(classify)" 'version false []'
edit 's/"1.0.0"/"1.1.0"/' Cargo.toml && echo 'edition = "2024"' >> Cargo.toml && git add -A && git commit -qm v2
expect "manifest with another change" "$(classify)" 'code true []'
edit 's/version = "1" }/version = "1.2" }/' Cargo.toml && git add -A && git commit -qm dep
expect "dependency version is code" "$(classify)" 'code true []'
edit 's/1.90/1.91/' Cargo.toml && git add -A && git commit -qm rv
expect "rust-version is code" "$(classify)" 'code true []'
edit 's/0.4.1/0.4.2/' Cargo.lock && git add -A && git commit -qm lock
expect "lockfile update is code" "$(classify)" 'code true []'
echo more >> src/main.rs && echo "- y" > changelog.d/y.fixed.md && git add -A && git commit -qm c
expect "main code" "$(classify)" 'code true []'
echo more >> apps/android/build.gradle.kts && git add -A && git commit -qm a
expect "component only" "$(classify)" 'code false ["android"]'
echo more >> plugins/p/SKILL.md && git add -A && git commit -qm p
expect "markdown in code-paths" "$(classify)" 'code true []'
echo more >> src/main.rs && git add -A && git commit -qm first
expect "first push builds all" "$(EVENT=push BEFORE=0000000000000000000000000000000000000000 classify)" 'code true ["android","ios","web"]'
mkdir -p .github/ISSUE_TEMPLATE site .claude && echo x > .github/ISSUE_TEMPLATE/bug.yml
echo x > site/index.html && echo x > Taskfile.yml && echo x > .claude/settings.json && echo x > .editorconfig
git add -A && git commit -qm ignored
expect "built-in and extra ignores" "$(classify)" 'docs false []'
mkdir -p web && echo x > web/app.ts && git add -A && git commit -qm web
expect "component by pattern" "$(classify)" 'code false ["web"]'
echo x > deny.toml && mkdir -p assets && echo x > assets/a.png && git add -A && git commit -qm g
expect "groups" "$(OUT='groups|main' classify)" 'true ["assets","deps"]'
echo more >> src/main.rs && git add -A && git commit -qm pr
expect "pull request: small matrix" "$(OUT=full classify)" false
edit 's/0.4.1/0.4.2/' Cargo.lock && git add -A && git commit -qm lock2
expect "lockfile: full matrix" "$(OUT='full|groups' classify)" '["deps"] true'
mkdir -p .github/workflows && echo x > .github/workflows/ci.yml && git add -A && git commit -qm wf
expect "workflow: full matrix" "$(OUT=full classify)" true
echo more >> src/main.rs && git add -A && git commit -qm push
expect "push to master: full matrix" "$(EVENT=push BEFORE=$base GITHUB_REF=refs/heads/master OUT=full classify)" true
echo doc >> README.md && git add -A && git commit -qm mqdoc
expect "merge queue: docs only, no build" "$(EVENT=merge_group GITHUB_REF=refs/heads/gh-readonly-queue/master/pr-1-abc OUT='kind|full' classify)" 'docs false'
echo more >> src/main.rs && git add -A && git commit -qm mqcode
expect "merge queue: code, full matrix" "$(EVENT=merge_group GITHUB_REF=refs/heads/gh-readonly-queue/master/pr-1-abc OUT='kind|full' classify)" 'code true'
# A stale base.sha: $base is older than the master that GitHub merged the pull request into, and
# another pull request changed the Android app and a workflow in between.
# stale_merge <name>: merges what is staged, as a pull request made from $base, into that newer master.
stale_merge() {
  git commit -qm "$1" && git branch -qf pr && git reset -q --hard "$base"
  mkdir -p .github/workflows && echo x > .github/workflows/ci.yml && echo other >> apps/android/build.gradle.kts
  git add -A && git commit -qm "other pull request"
  git merge -q --no-ff -m "merge $1" pr && git branch -qD pr
}
S='kind|main|components|full'
echo more >> src/main.rs && git add -A && stale_merge code
expect "stale base: only the pull request's own files" "$(OUT=$S classify)" 'code true [] false'
echo doc >> README.md && git add -A && stale_merge doc
expect "stale base: docs only" "$(OUT=$S classify)" 'docs false [] false'
edit 's/"1.0.0"/"1.1.0"/' Cargo.toml Cargo.lock && git add -A && stale_merge version
expect "stale base: version only" "$(OUT=$S classify)" 'version false [] false'
echo more >> src/main.rs && git add -A && stale_merge queue
expect "merge queue: the whole group since its base" \
  "$(EVENT=merge_group GITHUB_REF=refs/heads/gh-readonly-queue/master/pr-1-abc OUT='main|components' classify)" 'true ["android"]'
echo more >> src/main.rs && git add -A && stale_merge target
expect "pull_request_target: a merge at the base's tip keeps base.sha" \
  "$(EVENT=pull_request_target GITHUB_REF=refs/heads/master OUT='main|components' classify)" 'true ["android"]'
# Tiered CI: one platform's own code, the label ci:full and ci-mode: full. T prints the outputs in
# the order main, shared, components, groups, platforms, full.
T='main|shared|components|groups|platforms|full'
echo more >> src/main.rs && git add -A && git commit -qm shared
expect "tiers: shared code on a pull request" "$(OUT=$T classify)" 'true true [] [] [] false'
echo x > src/tray_windows.rs && git add -A && git commit -qm win
expect "tiers: one platform's code" "$(OUT=$T classify)" 'true false [] [] ["windows"] false'
mkdir -p src/apple && echo x > src/apple/a.rs && git add -A && git commit -qm apple
expect "tiers: a platform named like a component runs it" "$(OUT=$T classify)" 'true false ["ios"] [] ["ios","macos"] false'
mkdir -p src/win && echo x > src/win/a.rs && echo more >> src/main.rs && git add -A && git commit -qm both
expect "tiers: one platform's code and shared code" "$(OUT=$T classify)" 'true true [] [] ["windows"] false'
echo more >> apps/android/build.gradle.kts && git add -A && git commit -qm comp
expect "tiers: a component's code is not shared" "$(OUT=$T classify)" 'false false ["android"] [] [] false'
echo x > src/tray_windows.rs && git add -A && git commit -qm winpush
expect "tiers: one platform's code on master" "$(EVENT=push BEFORE=$base GITHUB_REF=refs/heads/master OUT=$T classify)" 'true false [] [] ["windows"] true'
echo more >> src/main.rs && git add -A && git commit -qm tag
all='true true ["android","ios","web"] ["assets","deps"] ["ios","macos","windows"] true'
expect "tiers: a release tag runs everything" "$(EVENT=push BEFORE=0000000000000000000000000000000000000000 GITHUB_REF=refs/tags/v1.0.0 OUT=$T classify)" "$all"
echo more >> apps/android/build.gradle.kts && git add -A && git commit -qm label
expect "ci:full label: everything" "$(FULL_LABEL=true OUT=$T classify)" "$all"
echo doc >> README.md && git add -A && git commit -qm labeldoc
expect "ci:full label: docs still build nothing" "$(FULL_LABEL=true OUT="kind|$T" classify)" 'docs false false [] [] [] false'
mkdir -p .github
for mode in 'full' '"full"  # every run' "'full'"; do
  printf 'stage: established\nci-mode: %s\n' "$mode" > .github/personal-rules.yml && echo more >> src/main.rs && git add -A && git commit -qm mode
  expect "ci-mode: $mode: everything" "$(OUT=$T classify)" "$all"
  mkdir -p .github
done
printf '# ci-mode: full\nci-mode: tiered\n' > .github/personal-rules.yml && echo more >> src/main.rs && git add -A && git commit -qm mode
expect "ci-mode: tiered" "$(OUT=$T classify)" 'true true [] [] [] false'
mkdir -p .github && printf 'ci-mode: full\n' > .github/personal-rules.yml && git add -A && git commit -qm modeonly
expect "ci-mode: the switch itself builds nothing" "$(OUT="kind|$T" classify)" 'docs false false [] [] [] false'
# Merge queue: a push to master skips macOS (and the ios component), which a daily refresh builds.
mq() { mkdir -p .github && printf 'stage: established\nmerge-queue: %s\n' "${1:-true}" > .github/personal-rules.yml; }
mq && echo more >> src/main.rs && git add -A && git commit -qm q1
expect "merge queue: a push to master skips macOS" "$(EVENT=push BEFORE=$base GITHUB_REF=refs/heads/master OUT=$T classify)" \
  'true true [] [] ["linux","windows"] false'
mq && mkdir -p src/apple && echo x > src/apple/a.rs && git add -A && git commit -qm q2
expect "merge queue: a push to master skips the ios component" "$(EVENT=push BEFORE=$base GITHUB_REF=refs/heads/master OUT=$T classify)" \
  'true false [] [] ["linux","windows"] false'
mq && echo more >> src/main.rs && git add -A && git commit -qm q3
expect "merge queue: its own runs build everything" "$(EVENT=merge_group GITHUB_REF=refs/heads/gh-readonly-queue/master/pr-1-abc OUT=full classify)" true
mq && echo more >> src/main.rs && git add -A && git commit -qm q4
expect "merge queue: skip-after-queue empty builds everything on master" "$(SKIP_AFTER_QUEUE='' EVENT=push BEFORE=$base GITHUB_REF=refs/heads/master OUT=full classify)" true
mq false && echo more >> src/main.rs && git add -A && git commit -qm q5
expect "no merge queue: a push to master builds everything" "$(EVENT=push BEFORE=$base GITHUB_REF=refs/heads/master OUT=full classify)" true
mq && echo doc >> README.md && git add -A && git commit -qm q6
expect "merge queue: docs on master build nothing" "$(EVENT=push BEFORE=$base GITHUB_REF=refs/heads/master OUT="kind|full" classify)" 'docs false'
# The refresh run: macOS and the quick tier, no components or groups.
old="$(($(date +%s) - 3 * 86400)) +0000"  # a commit from three days ago
R="kind|$T"
mq && echo more >> src/main.rs && git add -A && git commit -qm r1
expect "refresh: a manual run builds macOS" "$(REFRESH=true EVENT=workflow_dispatch GITHUB_REF=refs/heads/master OUT=$R classify)" \
  'code true false [] [] ["macos"] false'
mq false && echo more >> src/main.rs && git add -A && git commit -qm r2
expect "refresh: nothing without a merge queue" "$(REFRESH=true EVENT=schedule GITHUB_REF=refs/heads/master OUT=$R classify)" \
  'docs false false [] [] [] false'
mq && echo more >> src/main.rs && git add -A && git commit -qm r3
expect "refresh: nothing on another branch" "$(REFRESH=true EVENT=workflow_dispatch GITHUB_REF=refs/heads/work OUT=kind classify)" docs
mq && echo more >> src/main.rs && git add -A && GIT_COMMITTER_DATE="$old" git commit -qm r4
expect "refresh: a day with nothing new builds nothing" "$(REFRESH=true EVENT=schedule GITHUB_REF=refs/heads/master OUT=kind classify)" docs
mq && echo more >> src/main.rs && git add -A && GIT_COMMITTER_DATE="$old" git commit -qm r5
echo doc >> README.md && git add -A && git commit -qm r5b
expect "refresh: a day with only docs builds nothing" "$(REFRESH=true EVENT=schedule GITHUB_REF=refs/heads/master OUT=kind classify)" docs
mq && echo more >> src/main.rs && git add -A && GIT_COMMITTER_DATE="$old" git commit -qm r6
echo more >> src/main.rs && echo more >> apps/android/build.gradle.kts && git add -A && git commit -qm r6b
expect "refresh: a day with code builds macOS" "$(REFRESH=true EVENT=schedule GITHUB_REF=refs/heads/master OUT=$R classify)" \
  'code true false [] [] ["macos"] false'
mq && printf 'ci-mode: full\n' >> .github/personal-rules.yml && echo more >> src/main.rs && git add -A && git commit -qm r7
expect "refresh: ci-mode full still builds only macOS" "$(REFRESH=true EVENT=workflow_dispatch GITHUB_REF=refs/heads/master OUT=$R classify)" \
  'code true false [] [] ["macos"] false'

# ci-mode: linux-first: Linux everywhere, the others for their own code, and everything once a day.
lf() { mkdir -p .github && printf 'merge-queue: %s\nci-mode: linux-first  # Linux first\n' "${1:-true}" > .github/personal-rules.yml; }
Q=refs/heads/gh-readonly-queue/master/pr-1-abc
for ev in pull_request merge_group; do
  lf && echo more >> src/main.rs && git add -A && git commit -qm l1
  expect "linux-first: shared code, $ev" "$(EVENT=$ev GITHUB_REF=$Q OUT=$T classify)" 'true true [] [] ["linux"] false'
  lf && echo x > src/tray_windows.rs && git add -A && git commit -qm l2
  expect "linux-first: one platform's code, $ev" "$(EVENT=$ev GITHUB_REF=$Q OUT=$T classify)" 'true false [] [] ["linux","windows"] false'
  lf && edit 's/0.4.1/0.4.2/' Cargo.lock && git add -A && git commit -qm l3
  expect "linux-first: a lockfile, $ev" "$(EVENT=$ev GITHUB_REF=$Q OUT=full classify)" true
done
lf && echo doc >> README.md && git add -A && git commit -qm l4
expect "linux-first: docs in the queue build nothing" "$(EVENT=merge_group GITHUB_REF=$Q OUT="kind|$T" classify)" 'docs false false [] [] [] false'
lf && echo more >> src/main.rs && git add -A && git commit -qm l5
expect "linux-first: ci:full still runs everything" "$(FULL_LABEL=true OUT=$T classify)" "$all"
for queue in true false; do
  lf $queue && mkdir -p src/apple && echo x > src/apple/a.rs && echo more >> src/main.rs && git add -A && git commit -qm l6
  expect "linux-first: a push to master is Linux only (queue: $queue)" \
    "$(EVENT=push BEFORE=$base GITHUB_REF=refs/heads/master OUT=$T classify)" 'true true [] [] ["linux"] false'
  lf $queue && echo more >> src/main.rs && git add -A && GIT_COMMITTER_DATE="$old" git commit -qm l7
  echo more >> src/main.rs && git add -A && git commit -qm l7b
  expect "linux-first: the daily run tests everything (queue: $queue)" \
    "$(REFRESH=true EVENT=schedule GITHUB_REF=refs/heads/master OUT=$T classify)" "$all"
  lf $queue && echo more >> src/main.rs && git add -A && GIT_COMMITTER_DATE="$old" git commit -qm l8
  expect "linux-first: a day with nothing new builds nothing (queue: $queue)" \
    "$(REFRESH=true EVENT=schedule GITHUB_REF=refs/heads/master OUT=kind classify)" docs
done
lf && echo more >> src/main.rs && git add -A && git commit -qm l9
expect "linux-first: a run by hand tests everything" "$(EVENT=workflow_dispatch GITHUB_REF=refs/heads/master OUT=$T classify)" "$all"
lf && echo more >> src/main.rs && git add -A && git commit -qm l10
expect "linux-first: a release tag tests everything" \
  "$(EVENT=push BEFORE=0000000000000000000000000000000000000000 GITHUB_REF=refs/tags/v1.0.0 OUT=$T classify)" "$all"

# The labels ci:<name>: one more platform or component, in every mode.
echo more >> src/main.rs && git add -A && git commit -qm n1
expect "label: ci:windows" "$(LABELS='["bug","ci:windows"]' OUT=$T classify)" 'true true [] [] ["windows"] false'
echo more >> src/main.rs && git add -A && git commit -qm n2
expect "label: a component, and an unknown name" "$(LABELS='["ci:ios","ci:nope","ios"]' OUT=$T classify)" 'true true ["ios"] [] [] false'
echo doc >> README.md && git add -A && git commit -qm n3
expect "label: docs still build nothing" "$(LABELS='["ci:windows","ci:ios"]' OUT="kind|$T" classify)" 'docs false false [] [] [] false'
echo more >> apps/android/build.gradle.kts && git add -A && git commit -qm n4
expect "label: a platform needs the main build" "$(LABELS='["ci:macos"]' OUT=$T classify)" 'true false ["android"] [] ["macos"] false'
echo more >> src/main.rs && git add -A && git commit -qm n5
expect "label: none" "$(LABELS=null OUT=$T classify)" 'true true [] [] [] false'

# integration-branch: pull requests test Linux and what their labels ask for.
ib() { mkdir -p .github && printf 'stage: established\nintegration-branch: %s\n%s\n' "${1:-next}" "${2:-}" > .github/personal-rules.yml; }
for name in next '"next"  # batches' work/next; do
  ib "$name" && echo more >> src/main.rs && git add -A && git commit -qm i1
  expect "integration ($name): shared code" "$(OUT=$T classify)" 'true true [] [] ["linux"] false'
done
ib && echo x > src/tray_windows.rs && edit 's/0.4.1/0.4.2/' Cargo.lock && git add -A && git commit -qm i2
expect "integration: a platform's code and a lockfile stay on Linux" "$(OUT=$T classify)" 'true true [] ["deps"] ["linux"] false'
ib && echo x > src/tray_windows.rs && git add -A && git commit -qm i3
expect "integration: labels add platforms" "$(LABELS='["ci:windows","ci:macos"]' OUT=$T classify)" 'true false [] [] ["linux","macos","windows"] false'
ib && echo more >> apps/android/build.gradle.kts && mkdir -p ports/ios && echo x > ports/ios/a.swift && git add -A && git commit -qm i4
expect "integration: a changed component, not the ios one" "$(OUT=$T classify)" 'false false ["android"] [] ["linux"] false'
ib && mkdir -p ports/ios && echo x > ports/ios/a.swift && git add -A && git commit -qm i5
expect "integration: the ios component with its label" "$(LABELS='["ci:ios"]' OUT=$T classify)" 'false false ["ios"] [] ["linux"] false'
ib && echo more >> src/main.rs && git add -A && git commit -qm i6
expect "integration: ci:full runs everything" "$(FULL_LABEL=true LABELS='["ci:full"]' OUT=$T classify)" "$all"
ib next 'ci-mode: full' && echo more >> src/main.rs && git add -A && git commit -qm i7
expect "integration: ci-mode full runs everything" "$(OUT=$T classify)" "$all"
ib && echo doc >> README.md && git add -A && git commit -qm i8
expect "integration: docs build nothing" "$(OUT="kind|$T" classify)" 'docs false false [] [] [] false'
ib && echo more >> src/main.rs && git add -A && git commit -qm i9
expect "integration: a push to master is Linux only" "$(EVENT=push BEFORE=$base GITHUB_REF=refs/heads/master OUT=$T classify)" \
  'true true [] [] ["linux"] false'
ib && echo more >> src/main.rs && git add -A && GIT_COMMITTER_DATE="$old" git commit -qm i10
echo more >> src/main.rs && git add -A && git commit -qm i10b
expect "integration: the daily run tests everything" "$(REFRESH=true EVENT=schedule GITHUB_REF=refs/heads/master OUT=$T classify)" "$all"
ib && echo more >> src/main.rs && git add -A && git commit -qm i11
expect "integration: a run by hand and a tag test everything" "$(EVENT=workflow_dispatch GITHUB_REF=refs/heads/next OUT=$T classify)" "$all"
for off in "''" '# next'; do
  ib "$off" && echo more >> src/main.rs && git add -A && git commit -qm i12
  expect "integration: off ($off)" "$(OUT=$T classify)" 'true true [] [] [] false'
done

# --- changes.yml: with an integration branch, the default branch takes only promotions and hotfixes
step_script "$W/changes.yml" "name: Only promotions reach" > "$tmp/only.sh"
mkdir -p "$tmp/only/.github"
only() { # $1 the record's line, $2 head branch, $3 same repository, $4 hotfix label; prints the exit code
  echo "$1" > "$tmp/only/.github/personal-rules.yml"
  (cd "$tmp/only" && HEAD_REF=$2 SAME_REPO=$3 HOTFIX=$4 DEFAULT_BRANCH=master bash "$tmp/only.sh" > out 2>&1; echo $?)
}
N='integration-branch: next  # batches'
expect "only promotions: a work branch is refused" "$(only "$N" fix-x true false)" 1
expect "only promotions: the refusal says what to do" "$(grep -c '^::error::Pull requests go into next, not master' "$tmp/only/out")" 1
expect "only promotions: the integration branch itself is refused" "$(only "$N" next true false)" 1
expect "only promotions: a promotion passes" "$(only "$N" promote/2026-01-02 true false)" 0
expect "only promotions: a fork's promote/ branch is refused" "$(only "$N" promote/x false false)" 1
expect "only promotions: the label hotfix passes" "$(only "$N" fix-x true true)" 0
expect "only promotions: without an integration branch" "$(only 'stage: established' fix-x true false)" 0

# --- go-ci, rust-ci, cpp-ci: the quick matrix plus the platforms whose code changed
for w in go-ci rust-ci cpp-ci; do
  step_script "$W/$w.yml" "- id: matrix" > "$tmp/$w.sh"
  add() { FULL=$1 QUICK=$2 PLATFORMS=$3 GITHUB_OUTPUT=/dev/null bash -e "$tmp/$w.sh" | tr -d '\r'; }
  L='"ubuntu-26.04"' N='"windows-2025"' M='"macos-26"'
  expect "$w: quick plus windows" "$(add "[$L,$N,$M]" "[$L]" '["windows"]')" "matrix=[$L,$N]"
  expect "$w: linux is already there, ios is no runner" "$(add "[$L,$N,$M]" "[$L]" '["linux","ios","macos"]')" "matrix=[$L,$M]"
  expect "$w: an empty quick tier" "$(add "[$L,$N,$M]" "[]" '["linux","macos"]')" "matrix=[$L,$M]"
  expect "$w: a platform outside the full matrix" "$(add "[$L]" "[$L]" '["windows"]')" "matrix=[$L]"
  E='{"os":"windows-2025","preset":"w"}' Q='{"os":"ubuntu-26.04","preset":"l"}'
  expect "$w: matrix entries" "$(add "[$E]" "[$Q]" '["windows"]')" "matrix=[$Q,$E]"
  E='{"os":"windows-8core","cache":"windows-2025","preset":"w"}'
  expect "$w: a larger runner keeps its other fields" "$(add "[$E]" "[$Q]" '["windows"]')" "matrix=[$Q,$E]"
done
echo doc >> README.md && git add -A && git commit -qm pushdoc
expect "docs push to master: no build" "$(EVENT=push BEFORE=$base GITHUB_REF=refs/heads/master OUT='kind|full' classify)" 'docs false'

# --- cpp-ci.yml: how many tests run at once
step_script "$W/cpp-ci.yml" "name: Tests at once" > "$tmp/testjobs.sh"
mkdir "$tmp/cores"
testjobs() { # $1 the input, $2 the runner's cores
  printf '#!/bin/sh\necho %s\n' "$2" > "$tmp/cores/nproc" && chmod +x "$tmp/cores/nproc"
  PATH="$tmp/cores:$PATH" JOBS=$1 GITHUB_ENV=/dev/null bash -e "$tmp/testjobs.sh" | tr -d '\r'
}
expect "cpp-ci: a number of tests" "$(testjobs 4 16)" "CTEST_PARALLEL_LEVEL=4"
expect "cpp-ci: a test on each core" "$(testjobs cores 8)" "CTEST_PARALLEL_LEVEL=8"
expect "cpp-ci: at least 4 tests" "$(testjobs cores 2)" "CTEST_PARALLEL_LEVEL=4"

# --- cpp-ci.yml: objects that the build did not use leave the ccache cache
step_script "$W/cpp-ci.yml" "name: Drop what the build did not use" > "$tmp/drop.sh"
mkdir "$tmp/drop"
drop() { # $1 how ccache ends; prints what it was told and the step's own exit code
  printf '#!/bin/sh\necho "ccache $*"\nexit %s\n' "$1" > "$tmp/drop/ccache"
  printf '#!/bin/sh\necho 1090\n' > "$tmp/drop/date"
  chmod +x "$tmp/drop/ccache" "$tmp/drop/date"
  PATH="$tmp/drop:$PATH" BUILD_STARTED=1000 bash -e "$tmp/drop.sh" | head -2 | tr -d '\r' | tr '\n' ' '
}
expect "cpp-ci: drops what is older than the build" "$(drop 0)" "ccache --evict-older-than 91s ccache -s "
expect "cpp-ci: a clean-up that fails only warns" "$(drop 1)" \
  "ccache --evict-older-than 91s ::warning::ccache kept its old objects "

# --- cpp-ci.yml, rust-ci.yml, cpp-release.yml: who saves and reads caches, with and without an integration branch
input_default() { # $1 workflow, $2 input
  awk -v name="      $2:" '$0 == name { on = 1; next } on && /^      [^ ]/ { exit } on && /^        default:/ { sub(/^ *default: */, ""); gsub(/\047/, ""); print; exit }' "$W/$1"
}
# What the step "Integration branch" of workflow $1 says for the record $2 (no record: none).
record_says() {
  local d="$tmp/record"
  rm -rf "$d"; mkdir -p "$d/.github"
  if [ "$2" != none ]; then printf '%b\n' "$2" > "$d/.github/personal-rules.yml"; fi
  step_script "$W/$1" "name: Integration branch" > "$tmp/record.sh"
  (cd "$d" && GITHUB_OUTPUT="$d/out" bash -e "$tmp/record.sh" && sed 's/^integration=//' "$d/out")
}
# GitHub's expression $1, answered by jq for the input $2, the step's output $3 and the ref $4.
answer() {
  local e
  e=$(sed "s/'/\"/g; s/||/or/g; s/&&/and/g; s/inputs\.[a-z]*-cache/\$input/g; s/steps\.record\.outputs\.integration/\$on/g; s/github\.ref/\$ref/g" <<< "$1")
  jq -nc --arg input "$2" --arg on "$3" --arg ref "$4" "$e"
}
for f in cpp-ci.yml rust-ci.yml; do
  e=$(sed -nE 's/^ +save(-if)?: \$\{\{ (.*) \}\}$/\2/p' "$W/$f")
  saves() { for r in refs/heads/master refs/heads/main refs/pull/7/merge refs/heads/next refs/tags/v1.0.0; do answer "$e" "$1" "$(record_says "$f" "$2")" "$r"; done | joined_lines; }
  d=$(input_default "$f" save-cache)
  expect "$f: no record, only the default branch saves the cache" "$(saves "$d" none)" "true true false false false"
  expect "$f: no integration branch, only the default branch saves" "$(saves "$d" 'stage: established\n# integration-branch: next')" "true true false false false"
  expect "$f: an empty integration branch is none" "$(saves "$d" 'integration-branch:   # none')" "true true false false false"
  expect "$f: with an integration branch, every run saves" "$(saves "$d" 'stage: established\nintegration-branch: next  # x')" "true true true true true"
  expect "$f: save-cache default-branch wins over the record" "$(saves default-branch 'integration-branch: "next"')" "true true false false false"
  expect "$f: save-cache always wins over the record" "$(saves always none)" "true true true true true"
done
e=$(grep -A1 'name: Cache Qt' "$W/cpp-release.yml" | sed -n 's/^ *if: //p')
reads() { answer "$e" "$1" "$(record_says cpp-release.yml "$2")" refs/tags/v1.0.0; }
d=$(input_default cpp-release.yml qt-cache)
expect "cpp-release.yml: Qt from the cache, as ever" "$(reads "$d" none) $(reads "$d" 'stage: established')" "true true"
expect "cpp-release.yml: no cache with an integration branch" "$(reads "$d" "integration-branch: 'next'")" "false"
expect "cpp-release.yml: qt-cache wins over the record" "$(reads true 'integration-branch: next') $(reads false none)" "true false"

# --- changelog-check.yml: fragments and CHANGELOG.md on a pull request
step_script "$W/changelog-check.yml" "name: Fragments" > "$tmp/clcheck.sh"
mkdir "$tmp/k" && cd "$tmp/k" || exit 1
git init -q -b master
git config user.email test@example.com
git config user.name test
git config core.autocrlf false
mkdir changelog.d && echo doc > changelog.d/README.md && echo code > main.c
git add -A && git commit -qm base
kbase=$(git rev-parse HEAD)
clcheck() { # prints the exit code, then resets
  EVENT=${EVENT:-pull_request} BASE=$kbase bash "$tmp/clcheck.sh" > /dev/null 2>&1
  echo $?
  git reset -q --hard "$kbase"
}
echo more >> main.c && git add -A && git commit -qm c
expect "changelog-check: code without a fragment passes" "$(clcheck)" 0
echo "   " > changelog.d/e.fixed.md && git add -A && git commit -qm c
expect "changelog-check: an empty fragment fails" "$(clcheck)" 1
echo "- x" > changelog.d/x.misc.md && git add -A && git commit -qm c
expect "changelog-check: an unknown type fails" "$(clcheck)" 1
echo more >> main.c && echo "- y" > changelog.d/y.fixed.md && git add -A && git commit -qm c
expect "changelog-check: code with a fragment passes" "$(clcheck)" 0
echo "# Changelog" > CHANGELOG.md && git add -A && git commit -qm setup
expect "changelog-check: adding CHANGELOG.md passes" "$(clcheck)" 0
echo "# Changelog" > CHANGELOG.md && git add -A && git commit -qm setup
kbase=$(git rev-parse HEAD)
echo "edit" >> CHANGELOG.md && git add -A && git commit -qm edit
expect "changelog-check: editing CHANGELOG.md fails" "$(clcheck)" 1
echo "- z" > changelog.d/z.added.md && git add -A && git commit -qm frag
kbase=$(git rev-parse HEAD)
git rm -q changelog.d/z.added.md && echo "## [1.0.0]" >> CHANGELOG.md && git add -A && git commit -qm release
expect "changelog-check: a release edits CHANGELOG.md" "$(clcheck)" 0
# A fragment added and removed in the integration branch: the promotion shows only the new version.
new_version() { echo "## [1.1.0] - 2026-01-01" >> CHANGELOG.md && git add -A && git commit -qm version; }
new_version
expect "changelog-check: a new version without a removed fragment fails" "$(clcheck)" 1
kplain=$kbase
mkdir -p .github && echo "integration-branch: next" > .github/personal-rules.yml
echo "## [1.0.0] - 2025-01-01" >> CHANGELOG.md && git add -A && git commit -qm record
kbase=$(git rev-parse HEAD)
new_version
expect "changelog-check: integration branch, a promotion with a new version passes" "$(clcheck)" 0
echo "- by hand" >> CHANGELOG.md && git add -A && git commit -qm edit
expect "changelog-check: integration branch, an edit without a new version fails" "$(clcheck)" 1
edit '/^## \[1.0.0\]/d' CHANGELOG.md && git add -A && git commit -qm edit
expect "changelog-check: integration branch, taking a version out fails" "$(clcheck)" 1
echo "# integration-branch: next" > .github/personal-rules.yml && git add -A && git commit -qm off
kbase=$(git rev-parse HEAD)
new_version
expect "changelog-check: integration branch only in a comment changes nothing" "$(clcheck)" 1
kbase=$kplain
git reset -q --hard "$kbase"
# A stale base.sha: a release reached master after $kbase, before GitHub merged the pull request into it.
printf '# Changelog\n1\n2\n3\n4\n5\n' > CHANGELOG.md && git add -A && git commit -qm long
kbase=$(git rev-parse HEAD)
# stale_release <fragment>: merges what is staged, as a pull request made from $kbase, into a master
# where a release has removed that fragment (one newer than $kbase leaves no trace of its removal).
stale_release() {
  git commit -qm pr && git branch -qf pr && git reset -q --hard "$kbase"
  echo "- n" > "changelog.d/$1" && git add -A && { git diff --cached --quiet || git commit -qm frag; }
  git rm -q "changelog.d/$1" && echo "## [2.0.0]" >> CHANGELOG.md && git add -A && git commit -qm release
  git merge -q --no-ff -m merge pr && git branch -qD pr
}
echo more >> main.c && git add -A && stale_release new.added.md
expect "changelog-check: stale base, another pull request's release passes" "$(clcheck)" 0
edit '1s/$/ edited/' CHANGELOG.md && git add -A && stale_release z.added.md
expect "changelog-check: stale base, a release does not hide an edit" "$(clcheck)" 1
edit '1s/$/ edited/' CHANGELOG.md && git add -A && stale_release z.added.md
expect "changelog-check: pull_request_target keeps base.sha" "$(EVENT=pull_request_target clcheck)" 0

# --- changelog.sh and the notes release-publish.yml extracts
mkdir -p "$tmp/l/changelog.d" && cd "$tmp/l" || exit 1
echo doc > changelog.d/README.md
printf -- '- feature one\n' > changelog.d/a.added.md
printf 'fixed the crash\n  on start\n' > changelog.d/b.fixed.md
bash "$CL" check > /dev/null
expect "fragments check" "$?" 0
bash "$CL" release 1.2.0 > /dev/null
expect "release 1.2.0" "$?" 0
expect "fragments removed" "$(find changelog.d -name '*.md' ! -name README.md | wc -l | tr -d ' ')" 0
printf -- '- later\n' > changelog.d/c.changed.md
bash "$CL" release 1.3.0 > /dev/null
expect "newest section first" "$(grep -m1 '^## \[' CHANGELOG.md)" "## [1.3.0] - $(date -u +%Y-%m-%d)"
bash "$CL" release 1.3.0 > /dev/null 2>&1
expect "no fragments fails" "$?" 1
echo bad > changelog.d/x.md
bash "$CL" check > /dev/null 2>&1
expect "bad fragment name fails" "$?" 1
rm changelog.d/x.md
step_script "$W/release-publish.yml" "name: Notes" > "$tmp/notes.sh"
RUNNER_TEMP=$tmp VERSION=1.2.0 CHANGELOG=CHANGELOG.md bash "$tmp/notes.sh" > /dev/null
expect "notes first line" "$(head -1 "$tmp/notes.md")" "### Added"
expect "notes stop at next section" "$(grep -c 'later' "$tmp/notes.md")" 0

# --- release-publish.yml: update.json
step_script "$W/release-publish.yml" "name: Update manifest" > "$tmp/update.sh"
mkdir -p "$tmp/u/dist" && cd "$tmp/u" || exit 1
cp "$tmp/notes.md" .
for f in app-1.2.0-x86_64-pc-windows-msvc.zip app-1.2.0-x86_64-unknown-linux-gnu.tar.gz \
  app-1.2.0-aarch64-apple-darwin.tar.gz App-1.2.0-win64.exe app-v1.2.0.apk App-1.2.0.dmg \
  SHA256SUMS.txt app-1.2.0-x86_64-pc-windows-msvc.zip.sig; do
  echo "$f" > "dist/$f"
done
# A fake Android SDK: aapt2 of the newest stable version prints $AAPT2_OUT and exits with $AAPT2_EXIT.
for v in 9.0.0 36.0.0 36.1.0 37.0.0-rc1; do
  mkdir -p "sdk/build-tools/$v"
  # shellcheck disable=SC2016 # the script expands them
  printf '#!/bin/sh\necho "%s $*" >> "$AAPT2_LOG"\nprintf "%%b\\n" "$AAPT2_OUT"\nexit "$AAPT2_EXIT"\n' "$v" \
    > "sdk/build-tools/$v/aapt2"
  chmod +x "sdk/build-tools/$v/aapt2"
done
mkdir -p sdk/build-tools/38.0.0 empty-sdk # a version without aapt2, and an SDK without build tools
update() { # prints the exit code; update.json is in $tmp/u
  rm -f update.json aapt2.log
  ANDROID_HOME=${SDK-$tmp/u/sdk} AAPT2_LOG=$tmp/u/aapt2.log AAPT2_OUT=${AAPT2_OUT-com.example.app} \
    AAPT2_EXIT=${AAPT2_EXIT:-0} \
    RUNNER_TEMP=$tmp/u TAG=v1.2.0 VERSION=1.2.0 PRERELEASE=${PRERELEASE:-false} \
    UPDATE_ASSETS=${UPDATE_ASSETS:-} SERVER_URL=https://github.com GH_REPO=o/app \
    bash "$tmp/update.sh" > out 2>&1
  echo $?
}
uj() { jq -r "$1" update.json | tr -d '\r' | tr '\n' ' ' | sed 's/ $//'; }
expect "update.json: written" "$(update)" 0
expect "update.json: platforms from file names" "$(uj '.assets | keys[]')" \
  "android linux-x86_64 macos macos-aarch64 windows-x86_64"
expect "update.json: an installer before an archive" "$(uj '.assets["windows-x86_64"].name')" "App-1.2.0-win64.exe"
expect "update.json: collision warned" "$(grep -c '::warning::' out)" 1
expect "update.json: asset url" "$(uj '.assets.android.url')" \
  "https://github.com/o/app/releases/download/v1.2.0/app-v1.2.0.apk"
expect "update.json: sha256 and size" "$(uj '.assets.android | "\(.sha256) \(.size)"')" \
  "$(sha256sum dist/app-v1.2.0.apk | cut -d' ' -f1) $(wc -c < dist/app-v1.2.0.apk | tr -d ' ')"
expect "update.json: fields" "$(uj '"\(.schema) \(.version) \(.tag) \(.prerelease) \(.url)"')" \
  "1 1.2.0 v1.2.0 false https://github.com/o/app/releases/tag/v1.2.0"
expect "update.json: notes" "$(jq -r .notes update.json | head -1 | tr -d '\r')" "### Added"
schema="$root/plugins/personal-rules/reference/update-manifest.schema.json"
expect "update.json: has every field the schema requires" \
  "$(jq -r --argjson s "$(cat "$schema")" '. as $m | [$s.required[] | select(. as $k | $m | has($k) | not)] | length' update.json | tr -d '\r')" 0
expect "update.json: no extra fields" \
  "$(jq -r --argjson s "$(cat "$schema")" '[keys[] | select(. as $k | $s.properties | has($k) | not)] | length' update.json | tr -d '\r')" 0
entry=$(jq -c '.properties.assets.additionalProperties' "$schema")
expect "update.json: every asset fits the schema's fields" \
  "$(jq -r --argjson s "$entry" '[.assets[] | . as $a | ($s.required - keys) + (keys - ($s.properties | keys)) | .[]] | length' update.json | tr -d '\r')" 0
expect "update.json: an apk has its package" "$(uj '.assets.android.package')" com.example.app
expect "update.json: package fits the schema's pattern" \
  "$(jq -r --argjson s "$entry" '.assets.android.package | test($s.properties.package.pattern)' update.json | tr -d '\r')" true
expect "update.json: only an apk has a package" "$(uj '.assets | to_entries[] | select(.value | has("package")) | .key')" android
expect "update.json: aapt2 of the newest stable build tools, once" "$(cat aapt2.log)" \
  "36.1.0 dump packagename dist/app-v1.2.0.apk"
expect "update.json: package under another key" \
  "$(UPDATE_ASSETS='quest *.apk' update) $(uj '.assets.quest.package')" "0 com.example.app"
no_package() { # the exit code, whether android has a package, and the warnings about it
  echo "$(update) $(uj '.assets.android | has("package")') $(grep -c '::warning::update.json: no package for app-v1.2.0.apk' out)"
}
expect "update.json: no ANDROID_HOME, no package" "$(SDK='' no_package)" "0 false 1"
expect "update.json: no aapt2, no package" "$(SDK=$tmp/u/empty-sdk no_package)" "0 false 1"
expect "update.json: aapt2 fails, no package" "$(AAPT2_EXIT=1 no_package)" "0 false 1"
expect "update.json: aapt2 prints nothing, no package" "$(AAPT2_OUT='' no_package)" "0 false 1"
expect "update.json: aapt2 prints no package name" "$(AAPT2_OUT='error: bad file' no_package)" "0 false 1"
expect "update.json: aapt2 prints more than the name" "$(AAPT2_OUT='com.example.app\n::error::x' no_package)" "0 false 1"
expect "update.json: aapt2's output is not repeated" "$(grep -c '::error::' out)" 0
expect "update.json: prerelease" "$(PRERELEASE=true update) $(uj .prerelease)" "0 true"
expect "update.json: update-assets" "$(UPDATE_ASSETS=$'windows-x86_64 *.zip\n android *.apk\n' update) $(uj '[.assets | to_entries[] | "\(.key)=\(.value.name)"] | join(" ")')" \
  "0 android=app-v1.2.0.apk windows-x86_64=app-1.2.0-x86_64-pc-windows-msvc.zip"
expect "update.json: update-assets glob without a file fails" "$(UPDATE_ASSETS='linux-x86_64 *.AppImage' update)" 1
expect "update.json: update-assets bad key fails" "$(UPDATE_ASSETS='Windows *.zip' update)" 1
rm -rf dist
expect "update.json: no files" "$(update) $(uj '.assets | length')" "0 0"

# --- update-manifest.yml: the same Notes and Update manifest steps as release-publish.yml
for name in "name: Notes" "name: Update manifest"; do
  diff <(step_script "$W/release-publish.yml" "$name") <(step_script "$W/update-manifest.yml" "$name") > /dev/null
  expect "update-manifest.yml: $name as in release-publish.yml" "$?" 0
done

# --- release-publish.yml: generated-notes, against a fake gh that records its arguments
step_script "$W/release-publish.yml" "name: Publish" > "$tmp/publish.sh"
mkdir -p "$tmp/p/bin" && cd "$tmp/p" || exit 1
cat > bin/gh <<'EOF'
#!/usr/bin/env bash
case "$1 $2" in "release view") exit 1 ;; "release create") echo "$*" > "$GH_ARGS" ;; esac
EOF
chmod +x bin/gh
publish() { # $1 generated-notes, $2 notes text; prints the exit code and the notes flags
  printf '%s' "$2" > "$tmp/p/notes.md"; rm -f args
  PATH="$tmp/p/bin:$PATH" GH_ARGS="$tmp/p/args" RUNNER_TEMP=$tmp/p TAG=v1.2.0 VERSION=1.2.0 \
    PRERELEASE=false TITLE='' REPO_NAME=app GENERATED_NOTES=$1 bash "$tmp/publish.sh" > out 2>&1
  echo "$? $(grep -o -e '--notes-file' -e '--generate-notes' args 2>/dev/null | tr '\n' ' ' | sed 's/ $//')"
}
expect "publish: changelog notes only" "$(publish fallback '- x')" "0 --notes-file"
expect "publish: generated notes without a section" "$(publish fallback '')" "0 --generate-notes"
expect "publish: append generated notes" "$(publish append '- x')" "0 --notes-file --generate-notes"
expect "publish: append without a section" "$(publish append '')" "0 --generate-notes"
expect "publish: bad generated-notes fails" "$(publish sometimes '- x')" "1 "

# --- untested.sh: what merged without a test
UT="$root/plugins/personal-rules/scripts/untested.sh"
mkdir -p "$tmp/u/untested.d" "$tmp/u/.github" && cd "$tmp/u" || exit 1
bash "$UT" check > /dev/null
expect "untested: an empty folder is fine" "$?" 0
expect "untested: nothing to list" "$(bash "$UT" list)" ""
echo doc > untested.d/README.md
printf 'components:\n  - name: webos\n    language: other\n' > .github/personal-rules.yml
printf -- '- windows: never compiled.\n  Look at Program.\n- linux: the guard\n' > untested.d/a.md
printf -- '- windows: the toolbar\n' > untested.d/b.md
printf -- '- webos: the remote\n\n- manual: a real phone\n' > untested.d/c.md
bash "$UT" check > /dev/null
expect "untested: check, with a component of the record" "$?" 0
expect "untested: list by system, with continued lines" "$(bash "$UT" list windows manual)" \
  "$(printf 'manual\tuntested.d/c.md\ta real phone\nwindows\tuntested.d/a.md\tnever compiled. Look at Program.\nwindows\tuntested.d/b.md\tthe toolbar')"
expect "untested: list all" "$(bash "$UT" list | cut -f1 | joined_lines)" "linux manual webos windows windows"
bash "$UT" clear manual > /dev/null 2>&1
expect "untested: clear refuses manual" "$?" 2
again=0
for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
  bash "$UT" clear macos > /dev/null 2>&1 || again=$((again + 1))
done
expect "untested: clear knows a system every time" "$again" 0
bash "$UT" clear windws > /dev/null 2>&1
expect "untested: clear refuses an unknown system" "$?" 2
expect "untested: a refused clear removes nothing" "$(bash "$UT" list | wc -l | tr -d ' ')" 5
expect "untested: clear prints what it removed" "$(bash "$UT" clear windows webos | cut -f1,2 | tr '\t' ' ' | joined_lines)" \
  "webos untested.d/c.md windows untested.d/a.md windows untested.d/b.md"
expect "untested: clear keeps the rest" "$(bash "$UT" list | cut -f1,2 | tr '\t' ' ' | joined_lines)" \
  "linux untested.d/a.md manual untested.d/c.md"
expect "untested: clear removes continued lines too" "$(cat untested.d/a.md)" "- linux: the guard"
expect "untested: clear deletes a file left empty" "$(find untested.d -type f | LC_ALL=C sort | joined_lines)" "untested.d/README.md untested.d/a.md untested.d/c.md"
for bad in '- windos: a typo' '- windows:' 'windows was not tested' '' '  - windows: indented'; do
  printf '%s\n' "$bad" > untested.d/x.md
  bash "$UT" check > /dev/null 2>&1
  expect "untested: check refuses '$bad'" "$?" 1
done
bash "$UT" clear linux > /dev/null 2>&1
expect "untested: clear stops at a file that check refuses" "$([ -s untested.d/a.md ] && echo kept)" kept

# --- wait-pr.sh, against a fake gh that replays one line per poll: <state>|<all checks>|<required>
mkdir -p "$tmp/w/bin" && cd "$tmp/w" || exit 1
cat > bin/gh <<'EOF'
#!/usr/bin/env bash
# Fake gh for wait-pr.sh: each poll's `pr view` advances to the next line of $SCENARIO (the last
# repeats). $REQUIRED_CHECKS (one per line) is what the base branch's protection requires.
counter="$SCENARIO.n"
i=$(cat "$counter" 2>/dev/null || echo 0)
case "$*" in "pr view"*mergeStateStatus*) i=$((i + 1)); echo "$i" > "$counter" ;; esac
line=$(sed -n "${i}p" "$SCENARIO"); [ -n "$line" ] || line=$(tail -1 "$SCENARIO")
IFS='|' read -r state all required <<< "$line"
case "$*" in
  "pr view"*baseRefName*) echo master ;;
  "api repos/{owner}/{repo}/branches/"*) [ -n "${REQUIRED_CHECKS:-}" ] && echo "$REQUIRED_CHECKS" ;;
  "api "*) ;;
  "pr view"*) echo "${PR_STATE:-OPEN} $state" ;;
  *--required*--json*) echo "$required" ;;
  *--json*) echo "$all" ;;
esac
EOF
chmod +x bin/gh
wait_pr() { # $1 scenario lines; prints the exit code
  printf '%s\n' "$1" > scenario; rm -f scenario.n
  PATH="$tmp/w/bin:$PATH" SCENARIO="$tmp/w/scenario" WAIT_PR_INTERVAL=0 WAIT_PR_NO_CHECKS=0 \
    bash "$root/plugins/personal-rules/scripts/wait-pr.sh" 7 1 > out 2>&1
  echo "$? $(cat scenario.n)"
}
P='{"name":"build","bucket":"pending"}' OK='{"name":"build","bucket":"pass"}'
CI_OK='{"name":"CI result","bucket":"pass"}' CI_FAIL='{"name":"CI result","bucket":"fail"}'
X_FAIL='{"name":"macos","bucket":"fail"}'
expect "wait-pr: waits while a check that is not required is pending" \
  "$(wait_pr "UNSTABLE|[$CI_OK,$P]|[$CI_OK]
UNSTABLE|[$CI_OK,$P]|[$CI_OK]
CLEAN|[$CI_OK,$OK]|[$CI_OK]")" "0 3"
expect "wait-pr: waits for checks to appear" \
  "$(wait_pr "BLOCKED|[]|[]
BLOCKED|[$P]|[]
CLEAN|[$CI_OK,$OK]|[$CI_OK]")" "0 3"
expect "wait-pr: a required failure is final once nothing is pending" \
  "$(wait_pr "BLOCKED|[$CI_FAIL,$P]|[$CI_FAIL]
BLOCKED|[$CI_FAIL,$OK]|[$CI_FAIL]")" "1 2"
# A run cancelled by a newer one (job 10) left a failed CI result; the newer run (jobs 20, 30)
# is still building, then passes.
OLD_FAIL='{"name":"CI result","bucket":"fail","link":"https://github.com/o/r/actions/runs/1/job/10"}'
NEW_P='{"name":"build","bucket":"pending","link":"https://github.com/o/r/actions/runs/2/job/20"}'
NEW_B='{"name":"build","bucket":"pass","link":"https://github.com/o/r/actions/runs/2/job/20"}'
NEW_OK='{"name":"CI result","bucket":"pass","link":"https://github.com/o/r/actions/runs/2/job/30"}'
expect "wait-pr: a cancelled run's stale failure is replaced by the newer run" \
  "$(wait_pr "BLOCKED|[$OLD_FAIL,$NEW_P]|[$OLD_FAIL]
BLOCKED|[$OLD_FAIL,$NEW_P]|[$OLD_FAIL]
CLEAN|[$OLD_FAIL,$NEW_B,$NEW_OK]|[$OLD_FAIL,$NEW_OK]")" "0 3"
expect "wait-pr: the stale failure is not listed" "$(grep -c '^failed:' out)" 0
expect "wait-pr: a failure that is not required passes once all finish" \
  "$(wait_pr "UNSTABLE|[$CI_OK,$X_FAIL,$P]|[$CI_OK]
UNSTABLE|[$CI_OK,$X_FAIL]|[$CI_OK]")" "0 2"
expect "wait-pr: lists the failure that is not required" "$(grep -c '^failed: macos' out)" 1
expect "wait-pr: blocked by something other than checks" \
  "$(wait_pr "BLOCKED|[$CI_OK]|[$CI_OK]")" "1 3"
# The required check's workflow is still queued: only a failed optional check is listed, and the
# merge is blocked. That is a wait, not "blocked", until the required check reports.
expect "wait-pr: waits for a required check that has not reported yet" \
  "$(REQUIRED_CHECKS="CI result" wait_pr "BLOCKED|[$X_FAIL]|[]
BLOCKED|[$X_FAIL]|[]
BLOCKED|[$X_FAIL]|[]
BLOCKED|[$X_FAIL]|[]
CLEAN|[$X_FAIL,$CI_OK]|[$CI_OK]")" "0 5"
expect "wait-pr: without protection to read, a lone failed optional check is still blocked" \
  "$(wait_pr "BLOCKED|[$X_FAIL]|[]")" "1 3"
expect "wait-pr: conflict" "$(wait_pr "DIRTY|[$P]|[]")" "1 1"
expect "wait-pr: already merged" "$(PR_STATE=MERGED wait_pr "UNKNOWN|[$OK]|[]")" "3 1"

# --- wait-merged.sh, against a fake gh that replays one state per poll for each pull request
# (scenario.<n>, one state per line, the last repeats; FAIL: gh fails) and a fake git.
mkdir -p "$tmp/wm/bin" && cd "$tmp/wm" || exit 1
cat > bin/gh <<'GH'
#!/usr/bin/env bash
case "$*" in
  "pr list"*) cat "$OPEN_PRS"; exit 0 ;;
  *mergeCommit*) echo "abc$3"; exit 0 ;;
esac
s="$SCENARIO.$3" counter="$SCENARIO.$3.n"
i=$(( $(cat "$counter" 2>/dev/null || echo 0) + 1 )); echo "$i" > "$counter"
line=$(sed -n "${i}p" "$s"); [ -n "$line" ] || line=$(tail -1 "$s")
if [ "$line" = FAIL ]; then echo "no pull request" >&2; exit 1; fi
echo "$line"
GH
cat > bin/git <<'FAKE'
#!/usr/bin/env bash
echo "${BRANCH:-}"
FAKE
chmod +x bin/gh bin/git
wait_merged() { # $1 what to wait for; $2 minutes; then "<n>=<states>"...; prints the exit code
  local what=$1 minutes=$2 arg; shift 2
  rm -f scenario.*
  for arg in "$@"; do printf '%s\n' "${arg#*=}" > "scenario.${arg%%=*}"; done
  PATH="$tmp/wm/bin:$PATH" SCENARIO="$tmp/wm/scenario" WAIT_MERGED_INTERVAL=0 \
    bash "$root/plugins/personal-rules/scripts/wait-merged.sh" "$what" "$minutes" > out 2>&1
  echo "$?"
}
polls() { cat "scenario.$1.n"; }
expect "wait-merged: waits until merged" "$(wait_merged 7 1 $'7=OPEN\nOPEN\nMERGED') $(polls 7)" "0 3"
expect "wait-merged: names the merge commit" "$(grep -c '7=abc7' out)" 1
expect "wait-merged: closed without merging" "$(wait_merged 7 1 $'7=OPEN\nCLOSED')" 1
expect "wait-merged: still open at the time limit" "$(wait_merged 7 0 7=OPEN) $(polls 7)" "2 1"
expect "wait-merged: cannot read the pull request" "$(wait_merged 7 1 7=FAIL)" 3
expect "wait-merged: a later failed poll is retried" "$(wait_merged 7 1 $'7=OPEN\nFAIL\nMERGED')" 0
expect "wait-merged: several, until the last merges" \
  "$(wait_merged 7,9 1 7=MERGED $'9=OPEN\nOPEN\nMERGED') $(polls 7) $(polls 9)" "0 1 3"
expect "wait-merged: several, one closed" "$(wait_merged 7,9 1 7=OPEN 9=CLOSED)" 1
expect "wait-merged: the time limit names the ones still open" \
  "$(wait_merged 7,9 0 7=MERGED 9=OPEN) $(grep -c 'still open after 0 minutes: 9$' out)" "2 1"
cat > prs.json <<'JSON'
[{"number":9,"headRefName":"b","isDraft":false},{"number":7,"headRefName":"mine","isDraft":false},
{"number":8,"headRefName":"d","isDraft":true},{"number":5,"headRefName":"a","isDraft":false}]
JSON
echo '[]' > none.json
export OPEN_PRS="$tmp/wm/prs.json"
expect "wait-merged: all skips drafts and this branch" \
  "$(BRANCH=mine wait_merged all 1 5=MERGED $'9=OPEN\nMERGED') $(grep -c '^waiting for: 5,9$' out) $(grep -c '^skipped drafts: 8$' out)" "0 1 1"
expect "wait-merged: all with none open" "$(OPEN_PRS="$tmp/wm/none.json" wait_merged all 1)" 0

# --- pr-overview.sh, on a real repository whose origin holds the pull requests, and a fake gh
(
  mkdir -p "$tmp/po/bin" && cd "$tmp/po" && git init -q --bare -b master origin.git &&
    git clone -q origin.git work 2>/dev/null && cd work && git config user.name t && git config user.email t@t
  printf '1\n2\n3\n4\n5\n6\n7\n8\n9\n' > list.txt && echo a > a.txt && git add . && git commit -qm base &&
    git branch -M master && git push -q origin master
  pull() { # $1 number, $2 the commit to start from, $3 a command that makes the change
    git checkout -q --detach "$2" && eval "$3" && git add . && git commit -qm "pr $1" &&
      git push -q origin "HEAD:refs/pull/$1/head" && git tag "pr$1"
  }
  pull 1 master 'edit s/^1$/one/ list.txt'
  pull 2 master 'edit s/^9$/nine/ list.txt'
  pull 3 master 'edit s/^1$/uno/ list.txt'
  pull 4 pr2 'echo b > b.txt'
  git branch -q feature pr1 && git checkout -q master
) > "$tmp/po.log" 2>&1
cat > "$tmp/po/bin/gh" <<'GH'
#!/usr/bin/env bash
args="$*" jqf=""
while [ $# -gt 0 ]; do [ "$1" = --jq ] && jqf=$2; shift; done
case "$args" in
  "repo view"*) echo master ;;
  "pr list"*) [ "$PRS" = FAIL ] && { echo "not signed in"; exit 1; }; echo "$PRS" ;;
  "run list"*) jq -r "$jqf" <<< '[{"conclusion":"success","headSha":"1234567890"}]' ;;
  "api graphql"*) jq -r "$jqf" <<< "$QUEUE" ;;
esac
GH
chmod +x "$tmp/po/bin/gh"
cd "$tmp/po/work" || exit 1
pr() { # $1 number, $2 branch, $3 draft, $4 checks
  jq -nc --argjson n "$1" --arg b "$2" --argjson d "$3" --argjson c "$4" --arg h "$(git rev-parse "pr$1")" \
    '{number: $n, title: "t\($n)", headRefName: $b, headRefOid: $h, isDraft: $d, mergeStateStatus: "CLEAN",
      autoMergeRequest: null, statusCheckRollup: $c}'
}
passed='[{"name":"CI","startedAt":"1","conclusion":"CANCELLED"},{"name":"CI","startedAt":"2","conclusion":"SUCCESS"}]'
PRS=$( { pr 4 d false '[{"name":"CI","startedAt":"1","conclusion":""}]'; pr 3 c true '[{"name":"CI","conclusion":"FAILURE"}]'
  pr 2 b false '[]'; pr 1 feature false "$passed"; } | jq -sc .)
export PRS QUEUE='{"data":{"repository":{"mergeQueue":{"entries":{"nodes":[{"state":"QUEUED","pullRequest":{"number":2}}]}}}}}'
overview() { PATH="$tmp/po/bin:$PATH" bash "$root/plugins/personal-rules/scripts/pr-overview.sh" "$@" 2>&1; echo "exit $?"; }
before=$(git for-each-ref; git status --short)
out=$(overview)
has() { if grep -qE "$2" <<< "$out"; then pass "pr-overview: $1"; else fail "pr-overview: $1" "no '$2' in: $out"; fi; }
has "the queue" '^queue: #2 QUEUED$'
has "only a check's newest result counts" '^#1 [0-9a-f]{7} checks=passed state=CLEAN files=1 worktree=none branch=feature: t1$'
has "no checks" '^#2 .*checks=none'
has "a draft that failed" '^#3 .*checks=failed .*draft '
has "a check that runs" '^#4 .*checks=pending .*files=2'
has "two that conflict" '^conflict: #1 #3: list.txt$'
has "two that overlap and merge" '^overlap: #1 #2: list.txt$'
has "a stacked one" '^stacked: #4 holds #2$'
has "ends well" '^exit 0$'
expect "pr-overview: order, all clean" "$(overview order '#1,#2,#4' | cut -d' ' -f1,2 | joined_lines)" "ok #1 ok #2 ok #4 exit 0"
expect "pr-overview: order, a stacked one first brings the other" \
  "$(overview order 4,2 | grep -c '^ok #2 .*already in the ones before it$')" 1
expect "pr-overview: order leaves out the one that conflicts" \
  "$(overview order 1,3,2 | cut -d' ' -f1,2 | joined_lines)" "ok #1 conflict #3 ok #2 exit 1"
expect "pr-overview: order with one that is not open" "$(overview order 9 | tail -1)" "exit 3"
expect "pr-overview: changes no branch and no file" "$(git for-each-ref; git status --short)" "$before"
git commit -q --allow-empty -m moved && edit 's/^1$/eins/' list.txt && git commit -qam moved && git push -q origin master
out=$(overview)
has "one that conflicts with the base" '^conflict: #1 master: list.txt$'
QUEUE='{"data":{"repository":{"mergeQueue":null}}}'
expect "pr-overview: no merge queue" "$(overview | grep '^queue')" "queue: none"
expect "pr-overview: none open" "$(PRS='[]' overview | tail -2 | joined_lines)" "no open pull requests exit 0"
expect "pr-overview: cannot read" "$(PRS=FAIL overview | tail -1)" "exit 3"
git push -q origin master:next && mkdir -p .github && echo 'integration-branch: next  # batches' > .github/personal-rules.yml
expect "pr-overview: the integration branch is the base" "$(PRS='[]' overview | grep '^base' | cut -d' ' -f1,2)" "base: next"
rm .github/personal-rules.yml
unset PRS QUEUE

# --- run-report.sh: a test that passed on its second try shows, though the run is green
mkdir -p "$tmp/rr/bin" && cat > "$tmp/rr/bin/gh" <<'GH'
#!/usr/bin/env bash
case "$*" in
  "run list"*) [ -n "${NONE:-}" ] || echo 77 ;;
  "run view 77"*) echo '{"status":"completed","conclusion":"success","headBranch":"q/pr-5-a","url":"u"}' ;;
  "run view"*) echo "no such run"; exit 1 ;;
  *runs/77/jobs*) echo '{"jobs":[{"id":1,"name":"win","conclusion":"success","labels":["w"],"created_at":"2026-01-01T00:00:00Z","started_at":"2026-01-01T00:00:05Z","completed_at":"2026-01-01T00:01:05Z"},
    {"id":2,"name":"left out","conclusion":"skipped","labels":[]}]}' ;;
  *allow-escape*) echo "unknown flag" >&2; exit 1 ;;
  *jobs/1/logs*) printf '2026-01-01T00:00:09.1Z 1/2 Test #1: good ......   Passed  0.1 sec\r\n2026-01-01T00:00:10.1Z \033[31m2/2 Test #2: bad ......***Failed  9.0 sec\033[0m\r\n' ;;
esac
GH
chmod +x "$tmp/rr/bin/gh"
report() { PATH="$tmp/rr/bin:$PATH" bash "$root/plugins/personal-rules/scripts/run-report.sh" "$@" 2>&1; echo "exit $?"; }
out=$(report pr 5)
expect "run-report: the job's times" "$(grep '^job' <<< "$out")" "job: success waited 5s ran 60s on w: win"
expect "run-report: the test that needed a second try" "$(grep '^retried' <<< "$out")" \
  "retried in win: 2/2 Test #2: bad ......***Failed  9.0 sec"
expect "run-report: no queue run" "$(NONE=1 report pr 6 | tail -1)" "exit 3"
expect "run-report: cannot read" "$(report 78 | tail -1)" "exit 3"

# --- ci-paused.sh, against a fake gh that serves the variables of the repository and organization
mkdir -p "$tmp/cp/bin" "$tmp/cp/new/.github/workflows" "$tmp/cp/old/.github/workflows" "$tmp/cp/none"
cat > "$tmp/cp/bin/gh" <<'SH'
#!/usr/bin/env bash
# $REPO_VARS and $ORG_VARS are "<name>=<value>" words, or FAIL: gh prints its error and fails.
jqf=""; args="$*"
while [ $# -gt 0 ]; do [ "$1" = --jq ] && jqf=$2; shift; done
case "$args" in *organization-variables*) vars=${ORG_VARS:-} ;; *actions/variables*) vars=${REPO_VARS:-} ;; *) exit 9 ;; esac
[ "$vars" = FAIL ] && { echo '{"message":"Not Found"}'; exit 1; }
tr ' ' '\n' <<< "$vars" | jq -R 'select(length > 0) | split("=") | {name: .[0], value: .[1]}' \
  | jq -s '{variables: .}' | jq -r "$jqf"
SH
chmod +x "$tmp/cp/bin/gh"
for d in new old none; do git -C "$tmp/cp/$d" init -q; done
cp "$root/plugins/personal-rules/templates/workflows/ci-go.yml" "$tmp/cp/new/.github/workflows/ci.yml"
echo "name: CI" > "$tmp/cp/old/.github/workflows/ci.yml"
paused() { # $1 the repository; the rest goes to the script
  local d=$1; shift
  (cd "$tmp/cp/$d" && PATH="$tmp/cp/bin:$PATH" bash "$root/plugins/personal-rules/scripts/ci-paused.sh" "$@" 2>&1; echo "exit $?") | joined_lines
}
expect "ci-paused: not set" "$(paused new)" "ci=running source=none exit 0"
expect "ci-paused: other variables" "$(REPO_VARS="CI_PAUSED_X=on A=on" paused new)" "ci=running source=none exit 0"
expect "ci-paused: by the repository" "$(REPO_VARS="A=b CI_PAUSED=on" paused new)" "ci=paused source=repository exit 0"
expect "ci-paused: by the organization" "$(ORG_VARS="CI_PAUSED=On" paused new)" "ci=paused source=organization exit 0"
expect "ci-paused: the repository's off wins" "$(REPO_VARS="CI_PAUSED=off" ORG_VARS="CI_PAUSED=on" paused new)" "ci=running source=none exit 0"
expect "ci-paused: the repository's on wins" "$(REPO_VARS="CI_PAUSED=on" ORG_VARS="CI_PAUSED=off" paused new)" "ci=paused source=repository exit 0"
expect "ci-paused: the owner is a person" "$(ORG_VARS=FAIL paused new)" "ci=running source=none exit 0"
expect "ci-paused: GitHub cannot be asked" "$(REPO_VARS=FAIL paused new)" "ci=unknown source=none exit 0"
expect "ci-paused: a CI that does not read it" "$(REPO_VARS="CI_PAUSED=on" paused old)" "ci=not-migrated source=repository exit 0"
expect "ci-paused: no workflows" "$(REPO_VARS="CI_PAUSED=on" paused none)" "ci=running source=none exit 0"
# With an integration branch nothing is paused, unless a workflow still reads the variable.
for d in new old; do
  cp -r "$tmp/cp/$d" "$tmp/cp/$d-next" && echo 'integration-branch: next  # batches' > "$tmp/cp/$d-next/.github/personal-rules.yml"
done
expect "ci-paused: an integration branch ignores it" "$(ORG_VARS="CI_PAUSED=on" paused old-next)" "ci=running source=none exit 0"
expect "ci-paused: an integration branch whose CI reads it" "$(REPO_VARS="CI_PAUSED=on" paused new-next)" "ci=paused source=repository exit 0"
expect "ci-paused --notice: silent with an integration branch" "$(ORG_VARS="CI_PAUSED=on" paused old-next --notice)" "exit 0"
echo 'integration-branch:  # none' > "$tmp/cp/old-next/.github/personal-rules.yml"
expect "ci-paused: an empty integration-branch" "$(REPO_VARS="CI_PAUSED=on" paused old-next)" "ci=not-migrated source=repository exit 0"
expect "ci-paused --notice: silent while CI runs" "$(paused new --notice)" "exit 0"
expect "ci-paused --notice: silent without GitHub" "$(REPO_VARS=FAIL paused new --notice)" "exit 0"
out=$(REPO_VARS="CI_PAUSED=on" paused new --notice)
guide=$(grep -oE '[^ ]+/reference/ci-paused\.md' <<< "$out" || true)
if [ -n "$guide" ] && [ -f "$guide" ]; then pass "ci-paused --notice: names the guide"; else fail "ci-paused --notice: names the guide" "$out"; fi
expect "ci-paused --notice: a CI that does not read it" \
  "$(REPO_VARS="CI_PAUSED=on" paused old --notice | grep -c 'does not read it yet')" 1

# Every caller template, and this repository's own CI, starts nothing while CI is paused: the job that
# all others need has the condition, and so has the result job, which would else run always.
gate="vars.CI_PAUSED != 'on' || github.ref_type == 'tag' || github.event_name == 'workflow_dispatch'"
for f in "$root"/plugins/personal-rules/templates/workflows/ci-{android,cpp,generic,go,rust}.yml "$root/.github/workflows/ci.yml"; do
  name=${f#"$root"/}
  expect "pause: $name gates changes" "$(grep -A1 '^  changes:' "$f" | tail -1)" "    if: $gate"
  expect "pause: $name gates the result" "$(grep -A3 '^  ci-result:' "$f" | tail -1)" \
    "    if: always() && needs.changes.result != 'skipped'"
  # Jobs without needs would start on their own.
  expect "pause: $name has no other first job" \
    "$(awk '/^jobs:/{j=1;next} j&&/^  [a-z-]+:$/{if(n!=""&&!d)print n; n=$1; d=0} j&&/^    needs:/{d=1} END{if(!d)print n}' "$f" | joined_lines)" "changes:"
done

# --- templates/workflows/queue-cleanup.yml: cancels only queue runs whose branch is gone
step_script "$root/plugins/personal-rules/templates/workflows/queue-cleanup.yml" "name: Cancel abandoned runs" > "$tmp/qc.sh"
mkdir -p "$tmp/qc/bin" && cat > "$tmp/qc/bin/gh" <<'SH'
#!/usr/bin/env bash
# Serves $RUNS and $REFS, or fails when they say FAIL, and logs the runs to cancel.
args="$*" jqf=""
while [ $# -gt 0 ]; do [ "$1" = --jq ] && jqf=$2; shift; done
case "$args" in
  *POST*) id=${args%/cancel*}; id=${id##*/}; echo "$id" >> "$LOG"; [ "$id" != "${REFUSE:-}" ] ;;
  *matching-refs*) [ "$REFS" = FAIL ] && exit 1; jq -r "$jqf" <<< "$REFS" | tr -d '\r' ;;
  *actions/runs*) [ "$RUNS" = FAIL ] && exit 1; jq -r "$jqf" <<< "$RUNS" | tr -d '\r' ;;
esac
SH
chmod +x "$tmp/qc/bin/gh"
q=gh-readonly-queue/master
export RUNS='{"workflow_runs":[{"id":1,"status":"in_progress","head_branch":"'$q'/pr-1-aa"},
{"id":2,"status":"queued","head_branch":"'$q'/pr-2-old"},{"id":3,"status":"completed","head_branch":"'$q'/pr-3-gone"},
{"id":4,"status":"in_progress","head_branch":"'$q'/pr-2-new"},{"id":5,"status":"in_progress","head_branch":"feature"}]}'
export REFS='[{"ref":"refs/heads/'$q'/pr-1-aa"},{"ref":"refs/heads/'$q'/pr-2-new"}]'
cleanup() { # prints the exit code and the cancelled runs; never reaches the real gh
  : > "$tmp/qc/log"
  (PATH="$tmp/qc/bin:$PATH"; [ "$(command -v gh)" = "$tmp/qc/bin/gh" ] || exit 99
    GH_REPO=o/r LOG="$tmp/qc/log" PASSES=${PASSES:-1} PAUSE=0 bash "$tmp/qc.sh" > "$tmp/qc/out" 2>&1)
  echo "$? $(xargs < "$tmp/qc/log")"
}
expect "queue-cleanup: only the run without a branch" "$(cleanup)" "0 2"
expect "queue-cleanup: a run that ended meanwhile" "$(REFUSE=2 cleanup)" "0 2"
expect "queue-cleanup: no queue branches left" "$(REFS='[]' cleanup)" "0 1 2 4"
expect "queue-cleanup: no runs" "$(RUNS='{"workflow_runs":[]}' cleanup)" "0 "
expect "queue-cleanup: branches cannot be read" "$(REFS=FAIL cleanup)" "1 "
expect "queue-cleanup: runs cannot be read" "$(RUNS=FAIL cleanup)" "1 "
expect "queue-cleanup: every pass looks again" "$(PASSES=2 cleanup)" "0 2 2"
unset RUNS REFS

# --- bin/build-queue: heavy commands take turns, here with sleep in their place
BQ="$root/plugins/personal-rules/bin/build-queue"
bq="$tmp/bq"
mkdir -p "$bq/main/.github" && cd "$bq/main" || exit 1
export XDG_CONFIG_HOME="$bq/config" XDG_STATE_HOME="$bq/state"
cat > .github/personal-rules.yml <<'YML'
language: cpp
build-queue:   # what takes turns
  - task test
  - "cmake --build"   # each configuration
  # a comment
  - ctest
  - '!ctest*-R*'
  - task ios
  - '!task ios -- core'
components:
  - name: ios
YML
git init -q -b master && git add -A
git -c user.email=test@example.com -c user.name=test commit -qm base
git worktree add -q "$bq/one" && git worktree add -q "$bq/two"
# A stand-in for a build: notes its start and end in $bq/log.
job() { echo "echo +$1 >> '$bq/log'; sleep $2; echo -$1 >> '$bq/log'"; }
said() { for _ in $(seq 300); do grep -qs -e "$2" "$1" && return; sleep 0.1; done; echo "never said: $2"; }

"$BQ" sh -c 'exit 7'
expect "build-queue: off, it only runs the command" "$? $(ls "$bq")" "7 $(printf 'main\none\ntwo')"
"$BQ" --on > /dev/null
expect "build-queue: one place unless told otherwise" "$("$BQ" --status | head -1 | cut -d' ' -f4)" "places=1"
"$BQ" sh -c 'exit 7'
expect "build-queue: the exit code" "$?" 7
"$BQ" no-such-command 2> /dev/null
expect "build-queue: a command that is not there" "$?" 127
expect "build-queue: arguments stay as they are" "$("$BQ" printf '%s|' 'a b' '*' '')" 'a b|*||'

(cd "$bq/one" && exec "$BQ" sh -c "$(job one 2)") & said "$bq/log" +one
(cd "$bq/two" && exec "$BQ" sh -c "$(job two 0)" 2> "$bq/two.err") & said "$bq/two.err" "in one (process"
expect "build-queue: status names both" "$("$BQ" | sed -n 's/^\([a-z]*\): .* in \([a-z]*\) (.*/\1 \2/p' | joined_lines)" "runs one waits two"
wait
expect "build-queue: two worktrees take turns" "$(joined_lines < "$bq/log")" "+one -one +two -two"
expect "build-queue: the line is empty after" "$("$BQ" | tail -1)" "nothing runs or waits"

"$BQ" --on 2 > /dev/null; : > "$bq/log"
"$BQ" sh -c "$(job a 30)" & a=$!
"$BQ" sh -c "$(job b 30)" & b=$!
said "$bq/log" +a; said "$bq/log" +b
"$BQ" sh -c "$(job c 0)" 2> "$bq/c.err" & c=$!
said "$bq/c.err" "as 2 may run at once"
expect "build-queue: two places run two" "$(sort "$bq/log" | joined_lines)" "+a +b"
kill -TERM "$a"; wait "$a" 2> /dev/null; ended=$?; wait "$c"
expect "build-queue: a run told to stop frees its place" "$ended $(tail -2 "$bq/log" | joined_lines)" "143 +c -c"
kill -TERM "$b"; wait "$b" 2> /dev/null
expect "build-queue: and stops its command" "$(pgrep -f "echo -[ab] >> '$bq/log'" | wc -l | tr -d ' ')" 0

"$BQ" --on 1 > /dev/null; : > "$bq/log"
"$BQ" sh -c "$(job a 20)" & a=$!
said "$bq/log" +a
"$BQ" sh -c "$(job b 0)" 2> "$bq/b.err" & b=$!
said "$bq/b.err" "Ahead of it"
"$BQ" sh -c "$(job c 0)" 2> "$bq/c.err" & c=$!
said "$bq/c.err" "echo +b"
kill -TERM "$b"; wait "$b" 2> /dev/null
kill -KILL "$a"; wait "$a" 2> /dev/null; wait "$c"
pkill -f "echo -a >> '$bq/log'"  # what the killed one left running
expect "build-queue: a killed run and one that gave up block nobody" "$(joined_lines < "$bq/log")" "+a +c -c"

out=$("$BQ" "$BQ" echo inside)
expect "build-queue: one inside another does not wait for itself" "$out" inside
# shellcheck disable=SC2016 # for the inner shell
"$BQ" sh -c 'sleep 20 > /dev/null 2>&1 & echo $! > "$0"' "$bq/daemon"
expect "build-queue: what stays in the background holds no place" "$("$BQ" | tail -1)" "nothing runs or waits"
kill "$(cat "$bq/daemon")"

guard() { # what the hook does with the Bash command $1 in folder $2: the commands it wants in the queue
  jq -n --arg c "$1" --arg d "${2:-$bq/one}" \
    '{cwd: $d, tool_name: "Bash", tool_input: {description: "says \"command\": \"ctest\"", command: $c}}' |
    "$BQ" --guard 2>&1 | sed -n 's/^  build-queue //p' | joined_lines
}
expect "guard: a heavy command" "$(guard 'task test 2>&1 | tail -5')" "task test 2>"
expect "guard: names each one" "$(guard $'cd x && cmake --preset macos &&\nJOBS=4 cmake --build --preset macos -j 8 && time ctest --preset macos')" \
  "cmake --build --preset macos -j 8 ctest --preset macos"
expect "guard: lets the quick ones pass" "$(guard 'task ios -- core; ctest --preset macos -R tst_one; task tests')" ""
expect "guard: but not beside a heavy one" "$(guard 'task ios -- core && task ios')" "task ios"
expect "guard: with build-queue in front" "$(guard 'build-queue task test > log 2>&1; tail log')" ""
expect "guard: text is no command" "$(guard $'git commit -m "x; ctest" && grep "a|ctest" f; cat <<\'EOF\'\nctest --all\nEOF\necho task test')" ""
mkdir -p "$bq/other/.git"
expect "guard: a repository that did not opt in" "$(guard 'task test' "$bq/other")" ""
echo '{"cwd":"'"$bq/one"'","tool_input":{"command":"task test"}}' > "$bq/call"
"$BQ" --guard < "$bq/call" 2> /dev/null
expect "guard: exit code 2 refuses the call" "$?" 2
"$BQ" --guard < /dev/null
expect "guard: an input it does not know" "$?" 0
cd "$bq/one" || exit 1
# shellcheck disable=SC2016 # the backquotes are Markdown
expect "notice: names what takes turns" "$("$BQ" --notice | grep -c 'in front of: `task test`, `cmake --build`, `ctest`, `task ios` (not: ')" 1

# The merge turn: one worktree at a time, here with master and two worktrees that opted in.
turn_of() { "$BQ" | sed -n 's/^merge turn of main: \([a-z]*\).*/\1/p'; }
merges() { jq -n --arg c "$1" --arg d "$bq/one" '{cwd: $d, tool_input: {command: $c}}' | "$BQ" --guard > /dev/null 2>&1; echo $?; }
expect "merge turn: a repository that did not opt in" "$("$BQ" --merge-turn | cut -d: -f1) $(merges 'gh pr merge 5')" "no merge turn 0"
for w in one two; do printf 'integration-branch: next\nmerge-turn: true   # yes\n' >> "$bq/$w/.github/personal-rules.yml"; done
expect "merge turn: a merge without it is refused" "$(merges 'gh pr merge 5 --merge')" 2
expect "merge turn: but not one that says it needs none" "$(merges 'MERGE_TURN=none gh pr merge 5')" 0
expect "merge turn: nor another command" "$(merges 'gh pr view 5')" 0
expect "merge turn: free at first" "$("$BQ" --merge-turn | head -1)" "you have the merge turn of main now"
expect "merge turn: its worktree may merge" "$(merges 'gh pr merge 5 --merge')" 0
expect "merge turn: asked again, it stays" "$("$BQ" --merge-turn)" "you still have the merge turn of main"
(cd "$bq/two" && exec "$BQ" --merge-turn > "$bq/turn.out" 2> "$bq/turn.err") & t=$!
said "$bq/turn.err" "Ahead of it"
expect "merge turn: another worktree waits" "$(turn_of) $("$BQ" | grep -c '^  waits: main in two (process') $(wc -c < "$bq/turn.out" | tr -d ' ')" "one 1 0"
expect "merge turn: the other one cannot give it back" "$(cd "$bq/two" && "$BQ" --merge-done | cut -d' ' -f1-4) $(turn_of)" "this worktree does not one"
: > "$bq/log"
(cd "$bq/two" && exec "$BQ" sh -c "$(job first 3)") & said "$bq/log" +first
(cd "$bq/two" && exec "$BQ" sh -c "$(job later 0)" 2> "$bq/later.err") & p=$!
said "$bq/later.err" "Ahead of it"
"$BQ" sh -c "$(job turn 0)" 2> /dev/null
wait "$p"
expect "merge turn: its commands pass those that wait" "$(joined_lines < "$bq/log")" "+first -first +turn -turn +later -later"
"$BQ" --merge-done > /dev/null; wait "$t"
expect "merge turn: the next one gets it" "$(head -1 "$bq/turn.out") $(turn_of)" "you have the merge turn of main now two"
# The command of the worktree with the turn runs before anyone counts the short time against it.
(cd "$bq/two" && exec "$BQ" sh -c "$(job keeps 4)") & k=$!
said "$bq/log" +keeps
BUILD_QUEUE_LEASE=1 "$BQ" --merge-turn > "$bq/turn.out" 2>&1 & t=$!
sleep 2; held=$(turn_of); wait "$k" "$t"
expect "merge turn: a command keeps it, and it ends unused" "$held $(turn_of)" "two one"
"$BQ" --merge-turn > /dev/null; "$BQ" --merge-done > /dev/null
expect "merge turn: given back" "$(turn_of) $(merges 'gh pr merge 5')" " 2"
# shellcheck disable=SC2016 # the backquotes are text
expect "notice: names the merge turn and the branch" "$("$BQ" --notice | grep -c 'One worktree at a time merges here.*merge in `next`')" 1

# The history: what waited, ran, failed, and ran again after it had passed.
rm "$bq/state/personal-rules/build-queue/history.tsv"
"$BQ" true; "$BQ" false; "$BQ" true; (cd "$bq/two" && "$BQ" true)
expect "report: counts runs, failures and repeats" \
  "$("$BQ" --report | awk '/main: / { print $1, $2, $3, $NF }' | sort | joined_lines)" "1 1 0 false 3 0 1 true"
"$BQ" --merge-turn > /dev/null; "$BQ" --merge-done > /dev/null
expect "report: the merge turns" "$("$BQ" --report 1 | tail -1 | cut -d, -f1)" "merge turns of main: 1"
"$BQ" --report x 2> /dev/null
expect "report: days that are no number" "$?" 2
# Testing ahead of the turn: `one` merges first, `two` is first in line, `three` behind it. `./task` stands for
# the full tests: it runs $TASK. `lands` merges a branch into next on the server, as `gh pr merge` does.
# Each scenario has a folder and a queue of its own, so all run at the same time: most of it is waiting.
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com
queue_in() { local w=$1; shift; (cd "$ahead/$w" && "$BQ" "$@"); }
tests_in() { TASK=${2:-true} queue_in "$1" ./task test > /dev/null 2>&1; }
commits() { echo "$3" > "$ahead/$1/$2" && git -C "$ahead/$1" add "$2" && git -C "$ahead/$1" commit -qm "$2 in $1"; }
head_of() { git -C "$ahead/$1" rev-parse HEAD; }
lands() {
  git -C "$ahead/server" fetch -q "$ahead/main" "$1" && git -C "$ahead/server" merge -q --no-ff -m "merge $1" FETCH_HEAD
}
# 1 when the hook refuses the command $2 in the worktree $1 because of unmerged work of another session, else 0.
leaves() { jq -n --arg c "$2" --arg d "$ahead/$1" '{cwd: $d, tool_input: {command: $c}}' | "$BQ" --guard 2>&1 | grep -c 'Do not push or merge it'; }
# A new repository in which `one` has the turn and is ready, and `two` waits for it, with its commit on top.
builds_ahead() {
  mkdir -p "$ahead/server/.github"
  git init -q -b next "$ahead/server"
  printf 'build-queue:\n  - ./task test\nintegration-branch: next\nmerge-turn: true\n' > "$ahead/server/.github/personal-rules.yml"
  # shellcheck disable=SC2016 # for the inner shell
  printf '#!/bin/sh\neval "$TASK"\n' > "$ahead/server/task"; chmod +x "$ahead/server/task"
  git -C "$ahead/server" add .github task; git -C "$ahead/server" commit -qm base
  git clone -q "$ahead/server" "$ahead/main"
  for w in one two three; do
    git -C "$ahead/main" worktree add -q -b "$w" "$ahead/$w" origin/next; commits "$w" "$w.txt" "$w"
  done
  own=$(head_of two)
  queue_in one --merge-turn > /dev/null
  (cd "$ahead/two" && exec "$BQ" --merge-turn > "$ahead/two.out" 2> "$ahead/two.err") & turn=$!
  said "$ahead/two.err" "Ahead of it"
  (cd "$ahead/two" && exec "$BQ" --merge-ahead > "$ahead/offer" 2> "$ahead/offer.err") & offer=$!
  said "$ahead/offer.err" "waits until"
  [ "${1:-}" = waits ] && return
  tests_in one; wait "$offer"
  git -C "$ahead/two" merge -q --no-edit "$(head_of one)"
}

ahead_offer() {
  builds_ahead waits
  queue_in one true; TASK=true queue_in one ./task other; sleep 1.5
  expect "ahead: nothing before the full tests" "$(cat "$ahead/offer")" ""
  commits server moved.txt moved; git -C "$ahead/one" fetch -q origin
  tests_in one; sleep 1.5
  expect "ahead: nothing while the integration branch is not merged in" "$(cat "$ahead/offer")" ""
  git -C "$ahead/one" merge -q --no-edit origin/next
  echo change >> "$ahead/one/one.txt"; tests_in one; sleep 1.5
  expect "ahead: nothing on an uncommitted change" "$(cat "$ahead/offer")" ""
  git -C "$ahead/one" checkout -q one.txt
  (cd "$ahead/three" && exec "$BQ" --merge-turn > /dev/null 2> "$ahead/three.err") & third=$!
  said "$ahead/three.err" "Ahead of it"
  (cd "$ahead/three" && exec "$BQ" --merge-ahead > "$ahead/offer3" 2> /dev/null) & offer3=$!
  (tests_in one "echo +one >> '$ahead/log'; sleep 4") & k=$!
  said "$ahead/log" +one; said "$ahead/offer" worktree
  expect "ahead: the first in line hears of the commit while its tests run" \
    "$(head -1 "$ahead/offer") $(grep -c -e '^worktree: .*/one$' -e '^branch: one$' "$ahead/offer") $("$BQ" | grep -c '^runs: ')" "test ahead on $(head_of one) 2 1"
  sleep 1.5
  expect "ahead: the second in line does not" "$(cat "$ahead/offer3")" ""
  wait "$k"; kill "$third" "$offer3" "$turn"; wait "$third" "$offer3" "$turn" 2> /dev/null
  expect "ahead: only for one that waits" "$(cd "$ahead/three" && "$BQ" --merge-ahead 2> /dev/null | cut -d: -f1)" \
    "this worktree does not wait for the merge turn of main"
}

ahead_failed_run() {
  builds_ahead waits
  tests_in one false; sleep 1.5
  expect "ahead: nothing after a failed run" "$(cat "$ahead/offer")" ""
  kill "$offer"; wait "$offer" 2> /dev/null
  tests_in one; commits one more.txt more
  (cd "$ahead/two" && exec "$BQ" --merge-ahead > "$ahead/offer" 2> /dev/null) & offer=$!
  sleep 1.5
  expect "ahead: nor when the holder has another commit than its tests" "$(cat "$ahead/offer")" ""
  queue_in one --merge-done > /dev/null; wait "$turn" "$offer"
  expect "ahead: it ends when the turn comes" "$(cut -d: -f1 "$ahead/offer")" "nothing to test ahead"
}

# The same tree: merged without another run.
ahead_same_tree() {
  builds_ahead
  tests_in two
  expect "ahead: without the turn it says nothing of merging" "$(queue_in two --merge-tested) $?" "this worktree does not have the merge turn of main 1"
  expect "ahead: a push of the other's work is refused" \
    "$(leaves two 'git push -u origin two') $(leaves main "git -C '$ahead/two' push") $(leaves two 'MERGE_TURN=none gh pr merge 5') $(leaves one 'git push origin one') $(leaves two 'git status')" "1 1 1 0 0"
  lands one; queue_in one --merge-done > /dev/null; wait "$turn"
  expect "ahead: the turn names the next step" "$(grep -c -e '--merge-tested' "$ahead/two.out")" 1
  out=$(queue_in two --merge-tested); code=$?
  expect "ahead: the same tree needs no second run" "$code $(echo "$out" | cut -d: -f1 | sed -n 1p) $(echo "$out" | sed -n 2p)" "0 tested   ./task test"
  expect "ahead: and may be pushed then" "$(leaves two 'git push -u origin two')" 0
  lands two
  expect "ahead: the tree that merged is the one that was tested" "$(git -C "$ahead/server" rev-parse 'HEAD^{tree}')" "$(git -C "$ahead/two" rev-parse 'HEAD^{tree}')"
  queue_in two --merge-done > /dev/null
  expect "report: merges without a second run" "$("$BQ" --report | tail -1 | sed 's/.*, //')" "1 needed no second run"
}

# Its tests still run when the turn comes: it waits for them, and they keep the turn.
ahead_still_runs() {
  builds_ahead
  (tests_in two "echo +two >> '$ahead/log'; sleep 5") & k=$!
  said "$ahead/log" +two; lands one; queue_in one --merge-done > /dev/null; wait "$turn"
  sleep 1.5; held=$(BUILD_QUEUE_LEASE=0 "$BQ" | sed -n 's/^merge turn of main: \([a-z]*\).*/\1/p')
  queue_in two --merge-tested > "$ahead/tested" 2> "$ahead/tested.err"; code=$?
  expect "ahead: waits for tests that still run" "$code $(cut -d: -f1 "$ahead/tested" | head -1) $(grep -c 'Waits for its tests' "$ahead/tested.err") $held" "0 tested 1 two"
  wait "$k"
}

# Another tree: something else merged too.
ahead_other_tree() {
  builds_ahead
  tests_in two; commits two later.txt later; later=$(head_of two); tests_in two
  lands one; commits server other.txt other; queue_in one --merge-done > /dev/null; wait "$turn"
  out=$(queue_in two --merge-tested); code=$?
  expect "ahead: another tree is tested again" "$code $(echo "$out" | cut -d: -f1)" "1 test again"
  expect "ahead: and says how to go back" "$(echo "$out" | grep -c "git reset --keep $own\`, then \`git cherry-pick $later\`")" 1
  git -C "$ahead/two" reset -q --keep "$own"; git -C "$ahead/two" merge -q --no-edit origin/next
  expect "ahead: not tested until a run passed" "$(queue_in two --merge-tested | cut -d: -f1)" "not tested"
  tests_in two false
  expect "ahead: a failed run does not count" "$(queue_in two --merge-tested | sed -n '1p;2p' | joined_lines)" "failed on this tree:   ./task test"
  tests_in two; queue_in two --merge-tested > /dev/null
  expect "ahead: then it does" "$?" 0
  queue_in two --merge-done > /dev/null
  expect "report: a second run is not left out" "$("$BQ" --report | tail -1 | sed 's/.*, //')" "0 needed no second run"
}

# The holder fails and gives the turn back: the tree is the same, but its work did not merge.
ahead_failed_holder() {
  builds_ahead
  tests_in two; queue_in one --merge-done > /dev/null; wait "$turn"
  same=$(git -C "$ahead/two" merge-tree --write-tree HEAD origin/next)
  expect "ahead: a holder that failed leaves the tree the same" "$same" "$(git -C "$ahead/two" rev-parse 'HEAD^{tree}')"
  expect "ahead: its work is not merged by way of the other" "$(queue_in two --merge-tested | cut -d: -f1) $(leaves two 'git push') $(leaves two 'gh pr merge 5')" "test again 1 1"
  git -C "$ahead/main" checkout -q -b local-next origin/next
  git -C "$ahead/main" merge -q --no-ff -m two two
  expect "ahead: nor by a merge in the main checkout" "$(leaves main 'git push origin HEAD:next')" 1
  git -C "$ahead/main" reset -q --hard origin/next; git -C "$ahead/main" merge -q --no-ff -m one one
  expect "ahead: the holder's own merge there may go" "$(leaves main 'git push origin HEAD:next')" 0
  expect "ahead: given back, it says what the branch still has" "$(queue_in two --merge-done | grep -c "git reset --keep $own")" 1
  git -C "$ahead/two" reset -q --keep "$own"
  expect "ahead: gone back, it may push" "$(leaves two 'git push')" 0
}

# The holder changes its commit before it merges.
ahead_changed_holder() {
  builds_ahead
  tests_in two; git -C "$ahead/one" commit -q --amend -m amended; lands one
  queue_in one --merge-done > /dev/null; wait "$turn"
  expect "ahead: a holder that changed its commit" "$(queue_in two --merge-tested | cut -d: -f1)" "test again"
}

# What was tested must be the commit, from the start to the end.
ahead_dirty() {
  builds_ahead
  lands one; queue_in one --merge-done > /dev/null; wait "$turn"
  untested() { queue_in two --merge-tested 2> /dev/null | sed -n '1s/:.*//p'; }
  echo change >> "$ahead/two/two.txt"; tests_in two; git -C "$ahead/two" checkout -q two.txt
  expect "ahead: an uncommitted change is not tested" "$(untested)" "not tested"
  echo new > "$ahead/two/new.txt"; tests_in two; rm "$ahead/two/new.txt"
  expect "ahead: nor is a new file" "$(untested)" "not tested"
  tests_in two "echo change >> two.txt; git checkout -q two.txt"
  expect "ahead: nor a change that was undone during the run" "$(untested)" "not tested"
  tests_in two "git commit -q --allow-empty -m during"
  expect "ahead: nor a commit during the run" "$(untested)" "not tested"
  queue_in two true
  expect "ahead: nor by another command" "$(untested)" "not tested"
  tests_in two
  expect "ahead: the commit itself is" "$(untested)" "tested"
  queue_in two --merge-done > /dev/null
}

scenarios=(offer failed_run same_tree still_runs other_tree failed_holder changed_holder dirty)
for name in "${scenarios[@]}"; do
  (ahead="$bq/ahead-$name"; export XDG_STATE_HOME="$ahead/state"; "ahead_$name") > "$bq/ahead-$name.out" 2>&1 &
done
wait
for name in "${scenarios[@]}"; do cat "$bq/ahead-$name.out"; fails=$((fails + $(grep -c '^FAIL ' "$bq/ahead-$name.out"))); done
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
cd "$bq/one" || exit 1

# A ticket of a plugin before 1.14.0 has no state: it goes by number, and nothing passes it.
perl -e 'use Fcntl ":flock"; open my $f, ">", $ARGV[0]; flock $f, LOCK_EX; print $f "`old` in one (process 1)\n"; $f->flush; sleep 2' \
  -MIO::Handle "$bq/state/personal-rules/build-queue/1.ticket" & old=$!
# shellcheck disable=SC2016 # the backquotes are text
for _ in $(seq 50); do "$BQ" | grep -q '^runs:  `old`' && break; sleep 0.1; done
"$BQ" true 2> "$bq/old.err"; wait "$old"
# shellcheck disable=SC2016 # the backquotes are text
expect "build-queue: waits for a run of an older plugin" "$(grep -c '`old` in one' "$bq/old.err")" 1

"$BQ" --off > /dev/null
expect "merge turn: off with the computer" "$("$BQ" --merge-turn | cut -d: -f1) $(merges 'gh pr merge 5')" "no merge turn 0"
"$BQ" --guard < "$bq/call"
expect "guard: silent while the computer did not opt in" "$? $("$BQ" --notice)" "0 "
unset XDG_CONFIG_HOME XDG_STATE_HOME

# --- the always-on rules fit the SessionStart context limit, and plugin manifests stay in sync
cd "$root" || exit 1
size=$(wc -c < plugins/personal-rules/rules/AGENTS.md)
if [ "$size" -lt 9000 ]; then pass "rules/AGENTS.md is $size bytes"; else fail "rules/AGENTS.md size" "$size bytes, keep it under 9000"; fi
for field in name version description homepage repository; do
  v_claude=$(jq -r ".$field" plugins/personal-rules/.claude-plugin/plugin.json)
  v_agy=$(jq -r ".$field" plugins/personal-rules/plugin.json)
  expect "plugin.json .$field matches" "$v_agy" "$v_claude"
done

echo
if [ "$fails" -eq 0 ]; then echo "all tests passed"; else echo "$fails test(s) failed"; exit 1; fi
