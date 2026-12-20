---
name: merge-queue
description: Turn GitHub's merge queue on or off for an established repository - "on" adds a merge queue to the master ruleset that tests up to three pull requests at once, "off" removes it and requires branches to be up to date again. Records the choice as merge-queue in .github/personal-rules.yml. Use only when the user asks to turn the merge queue on or off.
argument-hint: on | off
disable-model-invocation: true
---

# Turn the merge queue on or off

The reference is [reference/features.md](../../reference/features.md)
(`${CLAUDE_PLUGIN_ROOT}/reference/features.md`, section "Stage `established`", "Merge queue").

The argument is `on` or `off`; without one, say which state the record holds and ask.

1. Read `.github/personal-rules.yml`. The stage must be `established` (an early repository merges
   locally and has no queue to use); else stop and say so. If `merge-queue` already matches the
   argument, check the ruleset (step 4) and report; stop unless it differs.
2. Check that `gh` is signed in with admin rights on the repository
   (`gh api repos/{owner}/{repo} --jq .permissions.admin`); without them, stop and say so.
3. **`on`**: in a worktree, make sure the CI workflow runs on `merge_group` (the templates have the
   trigger; a `custom` CI gets the line added to its `on:` block), set `merge-queue: true` in the
   record, copy [templates/workflows/queue-cleanup.yml](../../templates/workflows/queue-cleanup.yml)
   to `.github/workflows/`, which cancels the runs the queue abandons, commit
   (`ci: turn on the merge queue`) and merge it with `/personal-rules:mmp`, the
   usual way, while the ruleset has no queue yet. Without the trigger, the queue waits for a
   `CI result` that never comes. The queue's runs test every platform (reference, "Tiered CI"): that
   needs `changes.yml` pinned at v0.10.0 or newer, so raise an older ref here, and a `custom` CI
   must run its full tier on `merge_group`.
   **`off`**: do step 4 first, so nothing waits in a queue that is about to go; then, in a worktree,
   set `merge-queue: false`, delete `.github/workflows/queue-cleanup.yml`, commit (`ci: turn off the merge queue`) and merge with
   `/personal-rules:mmp`. Leave the `merge_group` trigger: it costs nothing without a queue.
4. Read the ruleset named `master` (`gh api repos/{owner}/{repo}/rulesets`, then
   `gh api repos/{owner}/{repo}/rulesets/<id>`). Build the new rules from it:
   - `on`: add the rule of [templates/github/ruleset-merge-queue.json](../../templates/github/ruleset-merge-queue.json)
     (`${CLAUDE_PLUGIN_ROOT}/templates/github/ruleset-merge-queue.json`), and set
     `strict_required_status_checks_policy` to `false` (the queue tests the combination, so
     branches need not be up to date).
   - `off`: remove the `merge_queue` rule, and set `strict_required_status_checks_policy` back to
     `true`.
   Show the user the changed rules, say what the queue settings mean (up to three pull
   requests tested at once, each on top of the ones before it, and those behind a failure tested
   again; up to five merged together when the newest commit passes; merge commits), and ask for a
   yes. Only then:
   `gh api -X PUT repos/{owner}/{repo}/rulesets/<id> --input <file>` (the file holds `name`,
   `target`, `enforcement`, `conditions`, `bypass_actors` and `rules`). With `off`, first list the queue
   (`gh api graphql -F owner='{owner}' -F repo='{repo}' -f query='query($owner:String!,$repo:String!){repository(owner:$owner,name:$repo){mergeQueue(branch:"master"){entries(first:50){nodes{pullRequest{number}}}}}}'`)
   and tell the user which pull requests leave it.
5. Report the new state, and how merging changes: with the queue, `/personal-rules:mmp` adds the
   pull request to the queue once its quick checks pass, the queue tests every platform, and
   GitHub merges it; a break on another platform no longer reaches `master`.
