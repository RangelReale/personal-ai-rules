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
   step 4, and say so. What reached `<name>` since it was cut waits for the next promotion. One from
   `promote/release-<version>` is only the version change of a release: wait until it is merged, then
   start here again.

## 2. Which systems to test

First make the worktree of the promotion, a branch of its own, so that `<name>` can go on meanwhile
without starting CI again: `git worktree add -b promote/<YYYY-MM-DD>
.claude/worktrees/promote-<YYYY-MM-DD> origin/<name>` (`-2`, `-3` for more in a day). There,
`git merge --no-edit origin/master`; on a conflict, resolve it when both sides make it clear, else stop
and report the files. `ci-paused.sh` there says `ci=paused`: stop, as a workflow still reads `CI_PAUSED`
and the promotion would pass without a test. Offer `/personal-rules:check ci`, which removes that. Then
run `untested.sh check` and `untested.sh list`: `untested.d/` holds what
merged without a test, by system, and what to look at. Fix a file that `check` refuses.

CI tests Linux, and the components whose code changed. Each other system needs a label on the pull
request: `ci:windows`, `ci:macos`, `ci:<component>` for one in `skip-after-queue` (such as `ci:ios`), or
`ci:full` for everything.

- **The argument names them:** use those labels.
- **No argument:** look at what the batch holds, and ask once, with a recommendation:
  - for each system, does it change code of its own (`git diff --name-only origin/master...origin/<name>`
    against `platforms` and `components` in `ci.yml`), or files that hold conditions for several?
  - what does `untested.d/` list for it?

  Recommend a label for a system with entries, and for one whose code changed, or that shared code can
  break, when no merged pull request says that it was tested there. Give the entries as the reason. Name
  what stays untested without the label, and the `manual` entries, which no CI run tests.

## 3. Open it

1. Keep the output of `untested.sh list` for step 4. Remove what this run tests, **now, as a commit after
   CI passed would start it again**: `untested.sh clear linux <each system with a label>`, and a component
   whose job runs because its code changed; `ci:full` is all of them. Not `linux` when the batch holds only
   documentation, which builds nothing. Commit it (`chore: remove what this promotion tests`).
2. Push, and open the pull request so that **CI starts once**. Into `master`, opening it and each label
   start a run of their own, so give it the labels while its base is `<name>`, where nothing runs:
   1. `gh pr create --base <name> --title "Promote <name>: <what the batch brings>" --body-file <file>
      --label <label>`;
   2. `gh pr edit <n> --base master`, which starts nothing;
   3. `gh pr view <n> --json baseRefName,labels` shows `master` and every label;
   4. `gh pr close <n>`, then `gh pr reopen <n>`, which starts the one run, with all the labels.
      `gh run list --branch promote/<date> --event pull_request` shows it; report it when there are more.

   Without a label, or when GitHub refuses the first step because the branch holds nothing that `<name>`
   lacks, use `--base master` at once and skip the rest. Never merge it while its base is `<name>`.
   The body lists the pull requests in it
   (`git log --first-parent --merges --format='- %s' origin/master..HEAD`), the systems that CI tests,
   the entries that this run tests, and those that stay (`untested.sh list`).

## 4. Wait and merge

`wait-pr.sh <n>` in the background (its exit codes: the `mmp` skill, step 4b).

- **Passed:** `gh pr merge <n> --merge` (with `merge-turn: true` in the record,
  `MERGE_TURN=none gh pr merge <n> --merge`: the turn is for the integration branch), and confirm
  that it is `MERGED`. For each entry removed in step 3, look in that system's log (`gh run view <run> --log --job <job>`) for the tests that it names. One
  that did not run, or was skipped, is still untested: put its entry back with step 5, never on the
  `promote/` branch before the merge.
- **Failed:** read `gh run view <run> --log-failed`. A flaky test: `gh run rerun <run> --failed`, once,
  and report it. Else fix it with a commit on the `promote/` branch and push, which runs CI again.
  Report a fix that is not small before making it.
- **`BEHIND`:** `master` got something meanwhile, such as an urgent fix. Merge `origin/master` in and
  push.

## 5. Take the fixes back

`git diff --quiet origin/<name>...origin/promote/<date>` fails when the promotion holds changes that
`<name>` lacks: entries removed from `untested.d/`, a fix from step 4, or an urgent fix from `master`. Then open a pull request from the
`promote/` branch into `<name>` and merge it, with a merge commit: CI tested those commits already. An entry to put back is one more
commit there, first. Otherwise do nothing: the merge commit alone need not go back.

## 6. Clean up and report

Remove the worktree and both copies of the `promote/` branch, and `git pull --ff-only origin master` in
the main checkout. Report the merge commit, what the batch held, which systems CI tested, which it
did not, and what `untested.d/` still lists. Send a push notification.
