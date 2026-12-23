---
name: promote
description: Bring the integration branch (integration-branch in .github/personal-rules.yml, such as next) to master in one tested pull request - picks which systems CI tests besides Linux, opens the pull request, waits for CI, merges it, and takes any fix back to the integration branch. Use when the user asks to promote, or to merge next (the integration branch) into master. Never start it unasked.
argument-hint: "[windows] [macos] [<component>] [full]"
---

# promote: bring the integration branch to master

**The user asking for this is the go-ahead** to push, open the pull request and merge it once CI
passes. `<name>` is the record's `integration-branch`; without one, stop and say so. Scripts are in
`${CLAUDE_PLUGIN_ROOT}/scripts/` (without that variable, resolve `../../scripts/` from this
`SKILL.md`'s absolute path).

## 1. What waits

1. `git fetch origin`. `git rev-list --count --no-merges origin/master..origin/<name>` is 0: say that
   nothing waits, and stop.
2. An open pull request from a `promote/` branch (`gh pr list --base master`): go on with that one from
   step 4, and say so. What reached `<name>` since it was cut waits for the next promotion.
3. `ci-paused.sh` says `ci=paused`: stop. The promotion would pass without a test, and `master` holds
   only what CI tested. The user can turn CI on (`/personal-rules:ci-pause off`).

## 2. Which systems to test

CI tests Linux, and the components whose code changed. Each other system needs a label on the pull
request: `ci:windows`, `ci:macos`, `ci:<component>` for one in `skip-after-queue` (such as `ci:ios`), or
`ci:full` for everything.

- **The argument names them:** use those labels.
- **No argument:** look at what the batch holds, and ask once, with a recommendation:
  - for each system, does it change code of its own (`git diff --name-only origin/master...origin/<name>`
    against `platforms` and `components` in `ci.yml`), or files that hold conditions for several?
  - which system did each merged pull request say it was tested on? The body lists the local checks.

  Recommend a label for a system whose code changed, or that shared code can break, and that no pull
  request was tested on after that change. Name what no one tested.

## 3. Open it

1. In a worktree: `git worktree add -b promote/<YYYY-MM-DD> .claude/worktrees/promote-<YYYY-MM-DD>
   origin/<name>` (`-2`, `-3` for more in a day). A branch of its own, so that `<name>` can go on
   meanwhile without starting CI again.
2. `git merge --no-edit origin/master`. On a conflict, resolve it when both sides make it clear; else
   stop and report the files.
3. Push, and open the pull request **with its labels at once**: each label added later starts CI again.
   `gh pr create --base master --title "Promote <name>: <what the batch brings>" --body-file <file>
   --label <label>`. The body lists the pull requests in it
   (`git log --first-parent --merges --format='- %s' origin/master..HEAD`), the systems that CI tests,
   and those that nobody tested.

## 4. Wait and merge

`wait-pr.sh <n>` in the background (its exit codes: the `mmp` skill, step 4b).

- **Passed:** `gh pr merge <n> --merge`, and confirm that it is `MERGED`.
- **Failed:** read `gh run view <run> --log-failed`. A flaky test: `gh run rerun <run> --failed`, once,
  and report it. Else fix it with a commit on the `promote/` branch and push, which runs CI again.
  Report a fix that is not small before making it.
- **`BEHIND`:** `master` got something meanwhile, such as an urgent fix. Merge `origin/master` in and
  push.

## 5. Take the fixes back

`git diff --quiet origin/<name>...origin/promote/<date>` fails when the promotion holds changes that
`<name>` lacks: a fix from step 4, or an urgent fix from `master`. Then open a pull request from the
`promote/` branch into `<name>` and merge it, with a merge commit: CI tested those commits already. Otherwise do
nothing: the merge commit alone need not go back.

## 6. Clean up and report

Remove the worktree and both copies of the `promote/` branch, and `git pull --ff-only origin master` in
the main checkout. Report the merge commit, what the batch held, which systems CI tested, and which it
did not. Send a push notification.
