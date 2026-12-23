#!/usr/bin/env bash
# Shows what decides in which order the open pull requests can merge. It changes nothing: every
# merge is tried in memory (git merge-tree), and no branch or worktree is touched.
#
#   pr-overview.sh                   every open pull request into the default branch, or into
#                                    `integration-branch` of .github/personal-rules.yml
#   pr-overview.sh order <n>,<n>...  merges these in this order, each on top of the ones before it
#
# The first form prints, one fact to a line:
#   base:     that branch, its commit, and how its newest finished CI run ended
#   queue:    the merge queue, first to last, or `none`
#   #<n> ...  one pull request: head commit, checks, merge state, files, worktree, branch, title
#   stacked:  #<a> holds the commits of #<b>, so merging #<a> merges both
#   conflict: two that do not merge with each other, or one that does not merge with the base
#   overlap:  two that change the same files and still merge
# A clean merge says only that the text fits: the queue's tests say whether the code does.
#
# Exit 0: printed; with `order`, every one merged cleanly.
# Exit 1: with `order`, at least one conflicts (it is left out, and the rest are still tried).
# Exit 3: something cannot be read (no gh login, not an open pull request, git older than 2.38).
set -uo pipefail
export GIT_AUTHOR_NAME=x GIT_AUTHOR_EMAIL=x@localhost GIT_COMMITTER_NAME=x GIT_COMMITTER_EMAIL=x@localhost
mode=${1:-all}
case "$mode" in
  all) ;;
  order) order=${2:?usage: pr-overview.sh order <number>[,<number>...]} ;;
  *) echo "usage: pr-overview.sh [order <number>[,<number>...]]"; exit 3 ;;
esac
stop() { echo "$1"; exit 3; }
field() { jq -r --argjson n "$1" ".[] | select(.number == \$n) | $2" <<< "$prs" | tr -d '\r'; }
joined() { paste -sd' ' - ; }

base=$(gh repo view --json defaultBranchRef --jq .defaultBranchRef.name 2>&1 | tr -d '\r') ||
  stop "cannot read the repository: $base"
integration=$(sed -n "s/^integration-branch:[[:space:]]*[\"']\{0,1\}\([A-Za-z0-9._/-]*\).*/\1/p" \
  "$(git rev-parse --show-toplevel 2>/dev/null)/.github/personal-rules.yml" 2>/dev/null | head -1)
base=${integration:-$base}
prs=$(gh pr list --state open --base "$base" --limit 100 --json \
  number,title,headRefName,headRefOid,isDraft,mergeStateStatus,autoMergeRequest,statusCheckRollup 2>&1) ||
  stop "cannot list the pull requests: $prs"
mapfile -t numbers < <(jq -r 'sort_by(.number)[].number' <<< "$prs" | tr -d '\r')

refs=("+refs/heads/$base:refs/remotes/origin/$base")
for n in "${numbers[@]}"; do refs+=("refs/pull/$n/head"); done
out=$(git fetch -q origin "${refs[@]}" 2>&1) || stop "cannot fetch: $out"
top=$(git rev-parse "origin/$base")

# Merges commit $2 into $1. Sets tree, and files: those in conflict. Returns 1 on a conflict.
try_merge() {
  local result code
  result=$(git merge-tree --write-tree --name-only --no-messages "$1" "$2" 2>&1)
  code=$?
  [ "$code" -le 1 ] || stop "git merge-tree fails (it needs git 2.38): $result"
  tree=$(head -1 <<< "$result")
  files=$(tail -n +2 <<< "$result" | sort -u | joined)
  return "$code"
}

if [ "$mode" = order ]; then
  IFS=', ' read -r -a wanted <<< "${order//#/}"
  conflicts=0
  for n in "${wanted[@]}"; do
    [[ $n =~ ^[0-9]+$ ]] || stop "not a number: $n"
    head=$(field "$n" .headRefOid)
    [ -n "$head" ] || stop "#$n is not an open pull request into $base"
    if git merge-base --is-ancestor "$head" "$top"; then
      echo "ok #$n ${head:0:7}: already in the ones before it"
    elif try_merge "$top" "$head"; then
      top=$(git commit-tree "$tree" -p "$top" -p "$head" -m "try #$n")
      echo "ok #$n ${head:0:7}"
    else
      echo "conflict #$n ${head:0:7}: $files"
      conflicts=1
    fi
  done
  exit "$conflicts"
fi

run=$(gh run list --workflow ci.yml --branch "$base" --status completed --limit 1 \
  --json conclusion,headSha --jq '.[0] // empty | "\(.conclusion) at \(.headSha[0:7])"' 2>/dev/null | tr -d '\r')
echo "base: $base ${top:0:7}, newest finished CI run: ${run:-none}"
# shellcheck disable=SC2016 # GraphQL variables, not shell expansions
queue=$(gh api graphql -F owner='{owner}' -F repo='{repo}' -F branch="$base" -f query='
  query($owner: String!, $repo: String!, $branch: String!) {
    repository(owner: $owner, name: $repo) { mergeQueue(branch: $branch) {
      entries(first: 50) { nodes { state pullRequest { number } } } } } }' \
  --jq '.data.repository.mergeQueue | if . == null then "none" else
    ([.entries.nodes[] | "#\(.pullRequest.number) \(.state)"] | join(", ") | if . == "" then "empty" else . end) end' \
  2>/dev/null | tr -d '\r')
echo "queue: ${queue:-cannot be read}"
[ "${#numbers[@]}" -gt 0 ] || { echo "no open pull requests"; exit 0; }

declare -A head_of changed worktree_of
while IFS=$'\t' read -r path branch; do worktree_of[$branch]=$path; done < <(
  git worktree list --porcelain | tr -d '\r' |
    awk '/^worktree /{p = substr($0, 10)} /^branch refs\/heads\//{print p "\t" substr($0, 19)}')

# Only the newest result of each check counts: a newer push cancels the run before it.
checks='[.statusCheckRollup[]? | {name: (.name // .context), at: (.startedAt // ""),
    is: (.conclusion // .state // "")}] | group_by(.name) | map(max_by(.at).is) |
  if length == 0 then "none"
  elif any(. == "FAILURE" or . == "ERROR" or . == "CANCELLED" or . == "TIMED_OUT" or . == "ACTION_REQUIRED") then "failed"
  elif any(. == "" or . == "PENDING" or . == "EXPECTED") then "pending" else "passed" end'
for n in "${numbers[@]}"; do
  head=$(field "$n" .headRefOid) branch=$(field "$n" .headRefName)
  head_of[$n]=$head
  changed[$n]=$(git diff --name-only "$top...$head" | sort)
  echo "#$n ${head:0:7} checks=$(field "$n" "$checks") state=$(field "$n" .mergeStateStatus)" \
    "$(field "$n" '(if .isDraft then "draft " else "" end) + (if .autoMergeRequest then "auto-merge " else "" end)')files=$(grep -c . <<< "${changed[$n]}")" \
    "worktree=${worktree_of[$branch]:-none} branch=$branch: $(field "$n" .title)"
done

for n in "${numbers[@]}"; do
  try_merge "$top" "${head_of[$n]}" || echo "conflict: #$n $base: $files"
done
for ((i = 0; i < ${#numbers[@]}; i++)); do
  for ((j = i + 1; j < ${#numbers[@]}; j++)); do
    a=${numbers[i]} b=${numbers[j]}
    if git merge-base --is-ancestor "${head_of[$a]}" "${head_of[$b]}"; then
      echo "stacked: #$b holds #$a"; continue
    elif git merge-base --is-ancestor "${head_of[$b]}" "${head_of[$a]}"; then
      echo "stacked: #$a holds #$b"; continue
    fi
    shared=$(comm -12 <(echo "${changed[$a]}") <(echo "${changed[$b]}") | grep . | joined)
    if ! try_merge "${head_of[$a]}" "${head_of[$b]}"; then echo "conflict: #$a #$b: $files"
    elif [ -n "$shared" ]; then echo "overlap: #$a #$b: $shared"; fi
  done
done
exit 0
