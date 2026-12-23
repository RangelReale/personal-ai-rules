#!/usr/bin/env bash
# Says whether the repository's CI is paused: the Actions variable CI_PAUSED is "on", set on the
# repository or on its organization (the repository's own value wins). Paused, every job of ci.yml is
# skipped, so `CI result` passes without testing anything and no runner is paid for.
#
# With `integration-branch` in .github/personal-rules.yml, CI starts only for a promotion, a release or a
# run by hand, so there is nothing to pause: the workflows do not read the variable, and CI is running.
#
#   ci-paused.sh            prints one line: ci=<state> source=<repository | organization | none>
#   ci-paused.sh --notice   for the SessionStart hook: prints what to do when paused, else nothing
#
# States: running       also when the variable is on, with an integration branch and no workflow that reads it
#         paused        the variable is on, and a workflow here reads it
#         not-migrated  the variable is on, but no workflow here reads it, so CI runs and costs as usual
#         unknown       GitHub could not be asked (no gh, no login, no network, no GitHub remote)
# The exit code is always 0: a session must start, and a caller reads the state.
set -uo pipefail
notice=false
[ "${1:-}" = --notice ] && notice=true
plugin=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
top=$(git rev-parse --show-toplevel 2>/dev/null || pwd)

report() { # $1 state, $2 source
  if [ "$notice" = false ]; then echo "ci=$1 source=$2"; exit 0; fi
  case "$1" in
    paused)
      echo "**CI is paused in this repository** (Actions variable CI_PAUSED is on, set by the $2)." \
        "\`CI result\` passes there without testing anything, so your local checks are the only ones." \
        "Before calling a change done, opening a pull request or merging, read and follow" \
        "$plugin/reference/ci-paused.md." ;;
    not-migrated)
      echo "CI_PAUSED is on (set by the $2), but this repository's CI does not read it yet, so CI still" \
        "runs and costs minutes. Tell the user once; \`/personal-rules:check ci\` adds it." ;;
  esac
  exit 0
}

# A repository without workflows has no CI to pause, and needs no question to GitHub.
[ -d "$top/.github/workflows" ] || report running none
command -v gh > /dev/null || report unknown none

# The value of CI_PAUSED in a list of variables. Fails when the list cannot be read.
value() {
  gh api --paginate "repos/{owner}/{repo}/actions/$1?per_page=30" \
    --jq '.variables[] | select(.name == "CI_PAUSED") | .value' 2>/dev/null
}
source=repository
paused=$(value variables) || report unknown none
if [ -z "$paused" ]; then
  source=organization
  # A repository of a person, not an organization, has no such list, and the request fails.
  paused=$(value organization-variables) || paused=""
fi
paused=$(tr -d '\r' <<< "$paused" | tr '[:upper:]' '[:lower:]')
[ "$paused" = on ] || report running none
if grep -rqs 'vars\.CI_PAUSED' "$top/.github/workflows"; then report paused "$source"; fi
if grep -qsE '^integration-branch:[[:space:]]*["'\'']?[A-Za-z0-9._/-]' "$top/.github/personal-rules.yml"; then
  report running none
fi
report not-migrated "$source"
