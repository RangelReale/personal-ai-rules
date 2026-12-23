# When CI is paused

The Actions variable `CI_PAUSED` is `on`, for the repository or its organization: every job of `ci.yml`
is skipped, so `CI result` passes **without testing anything**, on pull requests, in the merge queue,
on `master` and in the daily run. Only two runs still test: a release's tag, and
`gh workflow run ci.yml --ref <branch>`, by hand. The user turned it on because the minutes ran out,
so **your checks are the only ones before a release: do all that this computer can.**
`bash scripts/ci-paused.sh` in this plugin's folder says the state now; it can change during a session.

**With an `integration-branch` in the record** (such as `next`), the pause changes little: pull requests
into that branch run no CI anyway, and nothing is promoted to `master` until CI is on again. The
promotion then tests Linux, and each other system by its label. So the steps below hold with these
differences:
- the integration branch stands in for `master` in step 1;
- in steps 2 and 3, test on this system, with the components that the change affects. **Linux in Docker
  and the sanitizers are not needed**: run them only to find the cause of a failure, or when the user
  asks;
- in step 6, what this computer cannot test, or is not to test, goes to `untested.d/` as its README says.
  An ordinary change does not wait for it;
- before a release, `master` needs no second test here: CI tested it at the promotion. An urgent fix that
  reached `master` while CI was paused is the exception: test that commit as the steps say.

Pull requests, the ruleset and the merge queue work as usual. What changes is who tests:

1. **Bring the branch up to date first:** `git fetch origin`, `git merge origin/master`. No merge queue
   tests the combination now. When `master` gets code after your checks and before your merge, merge it
   and check again.
2. **List what CI would run** for this change, from `ci.yml` and its path rules: each job, on each
   system. Documentation-only and version-only changes need no build, as in CI. For anything else take
   the full run, not the quick one: every system and every component that the code affects.
3. **Run each one here**, with the repository's own commands (its `CLAUDE.md`, a section "When CI is
   paused" there first, then its Taskfile, then the language skill's "Check a change"):
   - this system: format, lint, the full build and all the tests;
   - **Linux in Docker, always when Docker is there** (`docker info`; installed but not running: start
     it, and wait until it answers), also when the tests passed on this system: the full build and all
     the tests, with the repository's container or task, else the language's official image and the
     source mounted read-only. Without Docker, WSL; without either, Linux goes on the list of what was
     not tested. A rule that keeps the Linux run or the sanitizers out of the routine because CI does
     them does not hold while CI is paused;
   - another system: a computer that `CLAUDE.local.md` says you can reach; else what checks it from
     here (`cargo check --target`, `GOOS=darwin go vet ./...`, `clang-cl`);
   - components, such as an Android app: their own tests, lint and build;
   - what CI checks besides builds: `actionlint` for a changed workflow, the changelog fragments.
   Run long ones in the background, one heavy build at a time.
4. **A failure stops the merge,** as a red CI would. A test that passes on a second try is reported.
5. **Say it in the pull request,** under a heading `Tested locally (CI is paused)`: each check, on which
   system, at which commit, its result; and by name what was **not** tested, such as macOS.
6. **What cannot be tested here** does not stop an ordinary change. Stop and ask when the change is to
   that system's own code, or likely to break it: the user can accept the risk, or have you run CI by
   hand on the branch, which costs minutes. Never start that run, or turn the variable off, on your own.

**Before a release,** do all of this on the commit to be tagged, also when each change was tested: the
release tests every system, and a failure there costs the most minutes of all.

**When CI is on again,** `master` holds commits that some systems never tested:
`gh workflow run ci.yml --ref master` tests them all, once. With an integration branch, the next
promotion does it instead.
