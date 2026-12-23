---
name: integration-branch
description: Turn an integration branch on or off for an established repository, or report its state - "on [name]" (default next) makes day-to-day pull requests go into that branch without any CI, so that master receives them in batches, through one pull request that /personal-rules:promote makes when the user asks; "off" goes back to pull requests straight into master. Records the choice as integration-branch in .github/personal-rules.yml. Use only when the user asks to turn an integration, staging or "next" branch on or off, or about its settings.
argument-hint: "on [name] | off | (none: report)"
disable-model-invocation: true
---

# Turn the integration branch on or off

The reference is [reference/features.md](../../reference/features.md)
(`${CLAUDE_PLUGIN_ROOT}/reference/features.md`, section "Stage `established`", "Integration branch").
`<name>` below is the branch, `next` unless the user names another.

Without an argument, report the record's `integration-branch`, the two rulesets, and how many commits
wait on it (`git rev-list --count --no-merges origin/master..origin/<name>`), then stop.

1. Read `.github/personal-rules.yml`. The stage must be `established`; else stop and say so. Check
   that `gh` has admin rights (`gh api repos/{owner}/{repo} --jq .permissions.admin`).
2. List the open pull requests (`gh pr list`): with `on`, those into `master` move to `<name>` in
   step 5; with `off`, those into `<name>` move to `master`.

## `on`

3. In a worktree:
   - set `integration-branch: <name>` and `merge-queue: false` in the record, and delete
     `.github/workflows/queue-cleanup.yml`;
   - raise the refs of the reusable workflows to v1.8.0 or newer: before v1.3.0 `changes.yml` ignores the
     key, or lets any pull request into `master`, and before v1.8.0 a promotion saves no compiler cache;
   - in `ci.yml`, `branches: [master]` under `pull_request`, and no `push` and no `schedule`, so that only
     promotions, releases and runs by hand start CI; the same in every other workflow that tests
     (sanitizers, audits);
   - no workflow reads `CI_PAUSED`: remove the `if` of `changes` in `ci.yml`, that condition in every other
     workflow, and the comments about it. A pause would let any pull request into `master` untested.
     Remove a section "When CI is paused" from `CLAUDE.md`, but keep what it says about local tests;
   - a `custom` CI: check the contract in the reference, "Integration branch";
   - Dependabot, when the repository has it: `target-branch: <name>` in each entry;
   - `untested.d/README.md`, from
     [templates/repo/untested.d-README.md](../../templates/repo/untested.d-README.md): pull requests list
     there what nothing tested. Add a file for what the merged ones already say was not tested;
   - `CLAUDE.md`: what it says about the merge queue, or about which systems a pull request tests.

   Commit (`ci: add the integration branch <name>`) and merge it into `master` with
   `/personal-rules:mmp`, the way the repository merged until now.
4. Show the user, and ask for one yes to all of it:
   - the ruleset of `master` without `merge_queue`, and with `strict_required_status_checks_policy`
     `true`: a promotion must hold what `master` has;
   - the new ruleset of `<name>`, from
     [templates/github/ruleset-integration.json](../../templates/github/ruleset-integration.json)
     (`${CLAUDE_PLUGIN_ROOT}/templates/github/ruleset-integration.json`), with the branch
     filled in. It requires no check: none runs there.

   Then create the branch from `master`'s new tip
   (`gh api -X POST repos/{owner}/{repo}/git/refs -f ref=refs/heads/<name> -f sha=<commit>`), and apply
   both rulesets (`gh api -X PUT repos/{owner}/{repo}/rulesets/<id> --input <file>`, and
   `-X POST repos/{owner}/{repo}/rulesets`). The default branch stays `master`: pull requests can read
   its compiler caches, and releases use it.
5. Create the labels that are missing (`gh label create "ci:<platform>" --description "Also test
   <platform> on this pull request into master"`): one for each platform but Linux that the CI has, and one for
   each component in `skip-after-queue`; and `hotfix` ("Urgent fix, straight into master: added by the owner only, never by an agent"), which
   you create and never add to a pull request. Move the open pull requests (`gh pr edit <n> --base <name>`),
   and tell the sessions that work on them.
6. Report how merging changes, and that `CI_PAUSED` has no effect here any more. When the repository has a
   value of its own (`gh variable list`), offer to delete it.

## `off`

3. Bring what waits on `<name>` to `master` first (`/personal-rules:promote`); stop if that fails. Show
   what `untested.d/` still lists, and delete the folder in step 4 only when the user says so.
4. In a worktree from `master`, remove `integration-branch` from the record, put the triggers of the
   workflows and the condition on `CI_PAUSED` back as the template has them, remove Dependabot's `target-branch`, commit (`ci: remove the integration branch`), and merge it into `master` with a
   pull request.
5. Move the open pull requests to `master` (`gh pr edit <n> --base master`). None had a CI
   run, and moving starts none: push to each, or add a label, before it merges.
6. After a yes, delete the ruleset of `<name>`, then the branch. Report, and offer
   `/personal-rules:merge-queue on`.
