#!/usr/bin/env bash
# Waits until pull requests are merged, so that work built on top of them can be brought up to
# date with master. It polls `gh pr view` and needs nothing else while it waits.
#
#   wait-merged.sh <number>[,<number>...] [minutes, default 55]
#   wait-merged.sh all [minutes]
#
# `all` is every open pull request when it starts, except drafts and the current branch's own;
# the output names them ("waiting for: 12,15"), and so does a time limit, so that a rerun waits
# for the same ones rather than for pull requests opened since.
#
# Exit 0: every pull request is merged (none open counts too); the output names the merge commits.
# Exit 1: a pull request was closed without merging; the user decides what happens next.
# Exit 2: some still open at the time limit; run it again with the numbers it prints.
# Exit 3: a pull request cannot be read on the first poll (a wrong number, no gh login).
#         A failed poll after that is taken as a network hiccup and polled again.
# Run it in the background. WAIT_MERGED_INTERVAL sets the seconds between polls.
set -uo pipefail
what=${1:?usage: wait-merged.sh <number>[,<number>...] | all [minutes]}
limit=$(( ${2:-55} * 60 ))
interval=${WAIT_MERGED_INTERVAL:-30}

if [ "$what" = all ]; then
  branch=$(git branch --show-current 2>/dev/null || true)
  if ! open=$(gh pr list --state open --limit 200 --json number,headRefName,isDraft 2>&1); then
    echo "cannot list open pull requests: $open"
    exit 3
  fi
  drafts=$(jq -r '[.[] | select(.isDraft) | .number] | join(",")' <<< "$open")
  [ -n "$drafts" ] && echo "skipped drafts: $drafts"
  what=$(jq -r --arg b "$branch" \
    '[.[] | select((.isDraft | not) and .headRefName != $b) | .number] | sort | join(",")' <<< "$open")
  if [ -z "$what" ]; then
    echo "no open pull requests to wait for"
    exit 0
  fi
fi
IFS=', ' read -r -a pending <<< "$what"
echo "waiting for: $(IFS=,; echo "${pending[*]}")"

elapsed=0 polls=0 merged=()
while :; do
  polls=$((polls + 1))
  still=()
  for n in "${pending[@]}"; do
    if state=$(gh pr view "$n" --json state --jq .state 2>&1); then
      case "$(tr -d '\r' <<< "$state")" in
        MERGED)
          commit=$(gh pr view "$n" --json mergeCommit --jq '.mergeCommit.oid // ""' 2>/dev/null | tr -d '\r')
          merged+=("$n=${commit:-unknown}") ;;
        CLOSED)
          echo "state=CLOSED pr=$n: closed without merging"
          exit 1 ;;
        *) still+=("$n") ;;
      esac
    elif [ "$polls" -eq 1 ]; then
      echo "cannot read pull request $n: $state"
      exit 3
    else
      still+=("$n")
    fi
  done
  pending=("${still[@]}")
  if [ "${#pending[@]}" -eq 0 ]; then
    echo "state=MERGED merge_commits: ${merged[*]}"
    exit 0
  fi
  if [ "$elapsed" -ge "$limit" ]; then
    echo "still open after $((limit / 60)) minutes: $(IFS=,; echo "${pending[*]}")"
    [ "${#merged[@]}" -gt 0 ] && echo "merged meanwhile: ${merged[*]}"
    exit 2
  fi
  sleep "$interval"
  elapsed=$((elapsed + interval))
done
