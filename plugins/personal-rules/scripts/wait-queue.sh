#!/usr/bin/env bash
# Waits until a pull request in the merge queue is merged. It polls GitHub and needs nothing else
# while it waits. Run it after `gh pr merge`, which adds the pull request to the queue (or turns on
# auto-merge, which adds it once its checks pass).
#
#   wait-queue.sh <number> [minutes, default 55]
#
# Exit 0: merged; the output names the merge commit.
# Exit 1: closed without merging.
# Exit 2: still queued at the time limit; run it again.
# Exit 3: the pull request cannot be read on the first poll (a wrong number, no gh login).
#         A failed poll after that is taken as a network hiccup and polled again.
# Exit 4: open, but neither queued nor set to auto-merge: its queue run failed or someone removed
#         it. The output lists the latest merge queue runs.
# Run it in the background. WAIT_QUEUE_INTERVAL sets the seconds between polls.
set -uo pipefail
n=${1:?usage: wait-queue.sh <number> [minutes]}
limit=$(( ${2:-55} * 60 ))
interval=${WAIT_QUEUE_INTERVAL:-30}

# shellcheck disable=SC2016 # GraphQL variables, not shell expansions
query='query($owner: String!, $repo: String!, $n: Int!) {
  repository(owner: $owner, name: $repo) { pullRequest(number: $n) {
    state mergeCommit { oid } mergeQueueEntry { state position } autoMergeRequest { enabledAt }
  } } }'

elapsed=0 polls=0
while :; do
  polls=$((polls + 1))
  if pr=$(gh api graphql -f query="$query" -F owner='{owner}' -F repo='{repo}' -F n="$n" \
      --jq .data.repository.pullRequest 2>&1) && [ -n "$pr" ] && [ "$pr" != null ]; then
    state=$(jq -r .state <<< "$pr")
    case "$state" in
      MERGED)
        echo "state=MERGED pr=$n merge_commit=$(jq -r '.mergeCommit.oid // "unknown"' <<< "$pr")"
        exit 0 ;;
      CLOSED)
        echo "state=CLOSED pr=$n: closed without merging"
        exit 1 ;;
    esac
    if [ "$(jq -r '.mergeQueueEntry == null and .autoMergeRequest == null' <<< "$pr")" = true ]; then
      echo "state=OPEN pr=$n: no longer in the merge queue"
      gh run list --event merge_group --limit 5 2>/dev/null
      exit 4
    fi
    entry=$(jq -r 'if .mergeQueueEntry then "queued: \(.mergeQueueEntry.state), position \(.mergeQueueEntry.position)" else "auto-merge on, waiting for checks" end' <<< "$pr")
  elif [ "$polls" -eq 1 ]; then
    echo "cannot read pull request $n: $pr"
    exit 3
  else
    entry="poll failed"
  fi
  if [ "$elapsed" -ge "$limit" ]; then
    echo "still waiting after $((limit / 60)) minutes ($entry)"
    exit 2
  fi
  sleep "$interval"
  elapsed=$((elapsed + interval))
done
