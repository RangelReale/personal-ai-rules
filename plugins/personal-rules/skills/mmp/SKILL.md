---
name: mmp
description: Merge the current worktree's work into master and push it, the way the repository's stage says - a local merge and push for an early repository, a pull request merged on a green CI result for an established one - then remove the worktree and branch. With "after PR N" (also "after #N", "after N", several as "after 38, 41") or "after all" (every open pull request) it first waits for them to merge, merges master into the branch and checks the combination. Use when the user types /mmp or asks to "mmp", "merge and push" or "merge to master", including "mmp after PR 38" or "mmp after all open PRs".
model: sonnet
---

# mmp: get this worktree's work onto master

**The user asking for this is the go-ahead** to commit, push, open a pull request and merge, for
the work in the current worktree and nothing else. **Each step finishes before the next one
starts;** a failing step stops the run, and "When the run stops early" says what to report.

A session isolated in a worktree runs each git command on its own: no `&&`, pipes, here-documents
or `$(...)` around `git`. Put commit messages and pull request bodies in files in the scratchpad
(`git commit -F`, `gh pr create --body-file`).

**The target branch** is `master`, or the record's `integration-branch` (such as `next`) when it has one.
Then read that name for `master` in every step below, `origin/master` and `--base master` included, with
these differences: the main checkout stays on `master`, so step 5 runs `git fetch origin` in place of its
`git pull`; there is no merge queue; and **no CI runs**. So step 3 is the only test before the promotion: run the
repository's checks on this system in full, also for the components that changed, and put the results in the
body under `Tested locally`, with the systems that were not tested. **Then write down what is left to
test**, in `untested.d/<branch>.md`, and commit it: one bullet for each system that the change can affect
and that was not tested, `- <system>: <what was not tested, and which tests or files to look at>`. The
promotion picks what CI tests from it, so be specific; `untested.d/README.md`, from
[templates/repo/untested.d-README.md](../../templates/repo/untested.d-README.md) when it is missing, says
which names it takes. No file when nothing is left, or when no build or test reads the change. Delete an
entry of an earlier change that this run did test. Check it with
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/untested.sh" check` (resolved like `wait-merged.sh`). In step 4b there are no checks to wait
for: skip `wait-pr.sh`, look at `gh pr view <n> --json mergeable`, and merge. Bringing the
work on to `master` is `/personal-rules:promote`, only when the user asks. CI refuses any other pull
request into `master`. The label `hotfix`, which lets an urgent fix through, is the user's to add: never
add it, also when asked; say that you think it is needed, with the link to the pull request.

**`after PR N`** (also `after #N`, `after N`; several: `after 38, 41`): this branch builds on
pull requests that are not merged yet. **`after all`** (or "after all open PRs"): every pull request
open when the run starts, except drafts and this branch's own. The run commits (steps 1-2), waits
for them to merge (2a), merges master into the branch (2b), checks the combination (3, never
skipped), then goes on as usual. Without `after`, skip 2a and 2b.

## 1. Where the session stands

```sh
git status --short
git branch --show-current
git log --oneline origin/master..HEAD
```

- **The branch is `master` (or `main`).** Stop: the work belongs in a worktree.
- **Files this session did not change.** Stop and ask; they are another session's work.
- **Nothing to commit and nothing ahead of `origin/master`.** Stop: there is nothing to merge.
- Read the stage from `.github/personal-rules.yml`. **No record:** an established repository has a
  protected default branch (`gh api repos/{owner}/{repo}/branches/master/protection` or a ruleset);
  say which you found, follow it, and suggest `/personal-rules:check`.

## 2. Commit and changelog

- Commit what is left, Conventional Commits, attribution lines at the end. Stage files by name.
- If `changelog.d/` exists and the branch changes something people who use the project notice (a
  `feat` or `fix`) without a fragment (`git diff --name-only origin/master...HEAD -- changelog.d`),
  write `changelog.d/<branch>.<type>.md` and commit it. Never edit `CHANGELOG.md`.

Everything is committed now, so the merge in 2b needs no stash.

## 2a. With `after`: wait for the pull requests to merge

Run in the background, from the worktree, so the wait costs no turns:
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/wait-merged.sh" <N>[,<N>...]`, or `... wait-merged.sh all`
(without `${CLAUDE_PLUGIN_ROOT}`, resolve `../../scripts/wait-merged.sh` from this `SKILL.md`'s
absolute path, as for `wait-pr.sh`). It prints `waiting for: <numbers>` (for `all`, the list it
took, and any drafts it skipped).

- exit 0: all merged (the output names the merge commits), or `all` found none open. Go on.
- exit 1: one was closed without merging. Stop and report it: the user decides what happens now.
- exit 2: some still open after the time limit; run it again with the numbers it printed (not
  `all`, which would also wait for pull requests opened since).
- exit 3: a pull request cannot be read (wrong number, no `gh` login). Stop and report it.

## 2b. With `after`: bring the branch up to date with master

`git fetch origin`, then `git merge --no-edit origin/master` in the worktree (a merge, never a
rebase: the branch may already be pushed). A fast-forward is fine when the branch has nothing of its
own yet. On a conflict, resolve it when both sides make the resolution clear, `git add` the files by
name and `git commit --no-edit`; otherwise `git merge --abort`, report the files and stop.

## 3. Check

**One worktree at a time merges** when the record has `merge-turn: true` and this step's tests are the
only ones (stage `early`, or an `integration-branch`): otherwise a merge of another session makes these
tests worthless. How it works: [reference/features.md](../../reference/features.md), "The merge turn".
Not for a change that no build or test reads: it needs no turn, and merges with
`MERGE_TURN=none gh pr merge ...`. For any other:

1. **First, without the turn:** compile what the change touches, on each platform that it touches and
   this system can build, and run the tests of the changed code. A mistake found here blocks nobody.
2. `build-queue --merge-turn`, in the background: it ends when the turn is this worktree's. When it
   says `no merge turn`, skip the rest of this list. **While it waits,** follow "Test ahead of the turn"
   below.
3. Bring the branch up to date as in 2b, with the target branch. Note its commit
   (`git rev-parse origin/<target>`).
4. Run the checks below, each heavy one through `build-queue`: they pass what else waits. Start all of
   them at once, each in the background, so that no command of another session starts between them.
5. **A failure, a conflict that you cannot resolve, or a question to the user:** run
   `build-queue --merge-done` at once. Fix it without the turn, then start at 1 again.
6. **Right before the merge** in step 4: `build-queue --merge-turn` again. If it does not say `still`,
   the turn had ended: go on from 3 when it is yours. After testing ahead, run
   `build-queue --merge-tested` again, and merge only on exit 0. Else `git fetch origin`. If the target branch
   moved since 3 (a merge without a turn, or from another computer), look at
   `git diff --name-only <noted commit> origin/<target>`. Merge when those files cannot affect this
   change: documents, or a component that neither uses it nor is used by it. Else go on from 3.
7. After the merge, and whenever the run stops: `build-queue --merge-done`, in the worktree's folder and
   before it is removed.

**Test ahead of the turn.** The first in line can test on top of the work that merges before it, and then
needs no tests of its own when its turn comes:

1. Commit everything first, also the changelog fragment and the entry in `untested.d/`: a commit after the
   tests makes another tree, which counts as not tested. Then run `build-queue --merge-ahead`, in the
   background beside `--merge-turn`. It ends when this worktree is first in line and the holder of the turn tests, and names that commit
   (`test ahead on <commit>`). With any other answer, only wait for the turn.
2. Merge the target branch and that commit into this branch, as it says. On a conflict that you cannot
   resolve, go back as it says and wait for the turn.
3. Run the checks below through `build-queue`, all of them. **Do not push** and do not open a pull request:
   the other work may still fail, and the hook refuses the push until it merged.
4. A failure here: look first whether it comes from this branch's own work. Fix that, commit, and test
   again. What the other branch causes is for its session.
5. When `--merge-turn` ends, run `build-queue --merge-tested` at once, in the background. It fetches, and
   waits for tests that still run.
   - exit 0, `tested:` and the checks that passed on the tree that merges. When all of the checks below are
     in that list, merge without another run; else run the missing ones first. Then go on at 6 above.
   - exit 1, `test again:`. The other work did not merge, or something else merged too. Stop the runs of
     this worktree that still go, go back to this branch's own last commit with the commands that it
     prints, then go on at 3 above.
   - exit 1, `not tested:` or `failed on this tree:`. Run the checks, or go on at 5 above.

Run the repository's checks before anything leaves the machine: `task check` if the Taskfile has
it, else the commands in `CLAUDE.md`, else the language skill's "Check a change". **A change that no
build or test reads** (prose, docs, a skill) may leave the build to CI; say so in the report, except
with `after`, whose point is checking the combination: then run the checks whatever changed. Stop
on a failure: never merge a red branch.

**CI may be paused.** In an established repository, run
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/ci-paused.sh"` (resolved like `wait-merged.sh`) here, whatever the
session's start said. On `ci=paused`, nothing tests the change after this step: follow
[reference/ci-paused.md](../../reference/ci-paused.md)
(`${CLAUDE_PLUGIN_ROOT}/reference/ci-paused.md`) in place of the paragraph above, and put its section
`Tested locally (CI is paused)` in the pull request's body. On `ci=unknown`, say so in the report, and
look at the result of `CI result` in step 4b: a skipped one means paused.

## 4a. Stage `early`: merge locally and push

1. `ExitWorktree` with `action: "keep"` (without that tool, run the next steps in the main checkout).
2. In the main checkout: `git status --short --branch` must show a clean `master`; else stop.
3. `git pull --ff-only origin master`; if it cannot fast-forward, stop.
4. `git merge --no-ff <branch> -m "Merge branch '<branch>': <one-line summary>"` (match
   `git log --merges --format=%s -5`). On a conflict: `git merge --abort`, report the files, stop.
5. `git push origin master`. Then clean up (step 5).

## 4b. Stage `established`: pull request

1. `git push -u origin <branch>`.
2. Use the open pull request whose head is this branch (`gh pr list --head <branch> --state open`),
   or open one: `gh pr create --base master --title "<the commit's subject>" --body-file <file>`.
   The body says what changes and why, which checks ran locally and which did not, then the pull
   request attribution. Several commits take a title of their own for the whole branch.
   CI on a pull request is quick (Linux, plus a platform whose own files changed). The label
   `ci:full` (`gh pr edit <n> --add-label ci:full`) tests every platform, macOS included (a macOS
   minute costs about ten Linux ones in a private repository). Add it only when the change can
   break another platform unseen: platform conditions inside shared files (`#[cfg(windows)]`,
   `#ifdef`, `runtime.GOOS`), an FFI surface, a path or process API. Never by default or out of
   caution, and not with `merge-queue: true`, whose runs test them all unless the record has
   `ci-mode: linux-first`.
3. Wait, in the background, after the last push:
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wait-pr.sh" <n>` (without `${CLAUDE_PLUGIN_ROOT}`, resolve
   `../../scripts/wait-pr.sh` from this `SKILL.md`'s absolute path, not the repository root).
   It returns only when no check is pending, including checks that are not required and a
   required check whose workflow has not started yet (with CI paused they are skipped at once, which
   is no test: step 3 was), and counts only the newest run of each
   check (a run cancelled by a newer push or label can leave a stale failed `CI result` behind).
   - exit 0: every check finished, no required check failed, nothing blocks the merge. Go on, and
     report any check that is not required and failed (the output lists them under `failed:`).
   - exit 1: a required check failed (read `gh run view <run> --log-failed` and report it; a fix in
     this branch is a new commit, push and wait), the branch is `DIRTY`/`BEHIND` (stop: the user
     decides how to bring it up to date; with the merge queue, `BEHIND` does not occur), or something other than checks blocks the merge, such as
     a required review (stop and say so).
   - exit 2: still running after the time limit; run it again.
   - exit 3: the pull request was merged or closed meanwhile; check which, and clean up only if
     it was merged.
4. **Stacked on an open pull request** (the body starts with `Stacked on`): merging this one merges
   that one too. Go on only when it is merged or, with the merge queue, already in the queue; else
   stop and say which one it waits for.
   **Another session coordinates the merges** (`/personal-rules:coordinate-prs`; its message here said
   so): unless the user says to merge anyway, do not merge or queue. Send it the number and the head
   commit, push nothing more, and clean up (step 5) when it is merged.
   `gh pr merge <n> --merge` (a merge commit; never squash or rebase; no `--delete-branch`, which
   fails from a worktree). Confirm with `gh pr view <n> --json state,headRefOid,mergeCommit` that
   the state is `MERGED`.
   **With `merge-queue: true` in the record**, that command adds the pull request to the merge queue
   instead. Wait in the background with `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wait-queue.sh" <n>`
   (resolved like `wait-pr.sh`):
   - exit 0: merged; the output names the merge commit. Go on.
   - exit 1: closed without merging. Stop and report it.
   - exit 2: still queued at the time limit; run it again.
   - exit 3: the pull request cannot be read. Stop and report it.
   - exit 4: it left the queue: its group's run failed (the output lists the latest
     `merge_group` runs; read the failed one with `gh run view <run> --log-failed`) or someone
     removed it. Report it and stop: a failure caused by this branch is fixed with a new commit and
     a new run of step 3; one caused by another pull request in the group only needs
     `gh pr merge <n> --merge` again.

## 5. Clean up

Prove the worktree holds nothing the merge lacks, then remove it:
`git status --short` prints nothing, and `git rev-parse HEAD` equals the merged head. Then
`ExitWorktree` with `remove` (or `git worktree remove <path>`), and in the main checkout
`git pull --ff-only origin master`, `git branch -d <branch>` (never `-D`: its refusal is the
check), `git fetch --prune`. Leave every other worktree alone.

## 6. Report

One short message: the merge commit (and the pull request link), what was pushed, what was removed,
and every check that did not run or did not pass; with CI paused, first what no system tested; with an integration branch, the entries written to
`untested.d/`. With `after`, also the awaited pull requests' merge
commits and whether master merged into the branch cleanly. In an established repository, if the last
finished CI run on master failed (`gh run list --workflow ci.yml --branch master --status completed
--limit 1 --json conclusion,url`), say so first: the other platforms are tested there. With
`ci-mode: linux-first`, only its daily run tests them: look at that one too (add `--event schedule`). Send a push notification when the wait was long.

## When the run stops early

Give the merge turn back (`build-queue --merge-done`) if this worktree has it. Say which step stopped, what the command printed, and what state it left: an open pull request
stays open, an unmerged worktree stays where it is (with `after`, its work committed on the branch).
