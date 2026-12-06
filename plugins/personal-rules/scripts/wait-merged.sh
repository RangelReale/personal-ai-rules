#!/usr/bin/env bash
# Waits until a pull request is merged, so that work built on top of it can be brought up to date
# with master. It polls `gh pr view` and needs nothing else while it waits.
#
#   wait-merged.sh <number> [minutes, default 55]
#
# Exit 0: the pull request is merged; the output names the merge commit.
# Exit 1: the pull request was closed without merging; the user decides what happens next.
# Exit 2: still open at the time limit; run it again.
# Exit 3: the pull request cannot be read on the first poll (a wrong number, no gh login).
#         A failed poll after that is taken as a network hiccup and polled again.
# Run it in the background. WAIT_MERGED_INTERVAL sets the seconds between polls.
set -uo pipefail
n=${1:?usage: wait-merged.sh <number> [minutes]}
limit=$(( ${2:-55} * 60 ))
interval=${WAIT_MERGED_INTERVAL:-30}

elapsed=0 polls=0
while :; do
  polls=$((polls + 1))
  if state=$(gh pr view "$n" --json state --jq .state 2>&1); then
    state=$(tr -d '\r' <<< "$state")
    case "$state" in
      MERGED)
        commit=$(gh pr view "$n" --json mergeCommit --jq '.mergeCommit.oid // ""' 2>/dev/null | tr -d '\r')
        echo "state=MERGED pr=$n merge_commit=${commit:-unknown}"
        exit 0 ;;
      CLOSED)
        echo "state=CLOSED pr=$n: closed without merging"
        exit 1 ;;
    esac
  elif [ "$polls" -eq 1 ]; then
    echo "cannot read pull request $n: $state"
    exit 3
  else
    state=unknown
  fi
  if [ "$elapsed" -ge "$limit" ]; then
    echo "state=${state:-unknown} pr=$n: not merged after $((limit / 60)) minutes"
    exit 2
  fi
  sleep "$interval"
  elapsed=$((elapsed + interval))
done
