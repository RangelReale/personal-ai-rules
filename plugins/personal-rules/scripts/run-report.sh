#!/usr/bin/env bash
# Says how long each job of a CI run waited and ran, and which tests passed only on another try.
#
#   run-report.sh <run id>
#   run-report.sh pr <number>   the newest merge queue run that tested this pull request first
#
# A test that failed and then passed leaves the run green, so only its log tells: ctest writes
# "***Failed" for the first try, and cargo-nextest "FLAKY" for the test.
#
# Exit 0: printed, whatever the run's result.
# Exit 3: the run cannot be read.
set -uo pipefail
run=${1:?usage: run-report.sh <run id> | pr <number>}
if [ "$run" = pr ]; then
  n=${2:?usage: run-report.sh pr <number>}
  run=$(gh run list --event merge_group --limit 50 --json databaseId,headBranch \
    --jq "[.[] | select(.headBranch | test(\"/pr-$n-\"))][0].databaseId // empty" 2>/dev/null | tr -d '\r')
  [ -n "$run" ] || { echo "no merge queue run of #$n"; exit 3; }
fi
info=$(gh run view "$run" --json status,conclusion,headBranch,url 2>&1) || { echo "cannot read run $run: $info"; exit 3; }
jq -r '"run: \(.status) \(.conclusion) \(.headBranch) \(.url)"' <<< "$info" | tr -d '\r'
jobs=$(gh api "repos/{owner}/{repo}/actions/runs/$run/jobs?per_page=100" 2>&1) || { echo "cannot read the jobs: $jobs"; exit 3; }
jq -r 'def secs(a; b): if a and b then "\((b | fromdate) - (a | fromdate))s" else "-" end;
  .jobs[] | select(.conclusion != "skipped") |
  "job: \(.conclusion // .status) waited \(secs(.created_at; .started_at)) ran \(secs(.started_at; .completed_at)) on \(.labels | join(",")): \(.name)"' \
  <<< "$jobs" | tr -d '\r'
while IFS=$'\t' read -r id name; do
  log=$(gh api --allow-escape-sequences "repos/{owner}/{repo}/actions/jobs/$id/logs" 2>/dev/null) ||
    log=$(gh api "repos/{owner}/{repo}/actions/jobs/$id/logs" 2>/dev/null) ||
    { echo "no log: $name"; continue; }
  sed -E $'s/\x1b\\[[0-9;]*m//g; s/^[0-9T:.-]+Z //' <<< "$log" | tr -d '\r' |
    grep -E 'Test +#[0-9]+: .*\*\*\*|^ *FLAKY ' | sort -u | sed "s|^ *|retried in $name: |"
done < <(jq -r '.jobs[] | select(.conclusion == "success") | [.id, .name] | @tsv' <<< "$jobs" | tr -d '\r')
exit 0
