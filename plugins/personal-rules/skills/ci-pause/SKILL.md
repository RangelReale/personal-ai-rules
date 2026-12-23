---
name: ci-pause
description: Pause or resume CI with the Actions variable CI_PAUSED, for this repository, some repositories or a whole organization - paused, pull requests, the merge queue, master and daily runs start no runner and cost nothing, Claude tests everything it can locally, and releases still test everything. Without an argument, says whether CI is paused. Use only when the user asks to pause, disable, turn off, resume or turn on CI, or whether it is paused.
argument-hint: "on | off [org | repository ...]"
---

# Pause or resume CI

How it works: [reference/features.md](../../reference/features.md)
(`${CLAUDE_PLUGIN_ROOT}/reference/features.md`, feature `ci`, "Pausing CI"). What it asks of you while
it is on: [reference/ci-paused.md](../../reference/ci-paused.md)
(`${CLAUDE_PLUGIN_ROOT}/reference/ci-paused.md`).

The state here: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/ci-paused.sh"` (without `${CLAUDE_PLUGIN_ROOT}`,
resolve `../../scripts/ci-paused.sh` from this `SKILL.md`'s absolute path). Without an argument, report
it and stop.

What changes: this repository; with names after `on` or `off` (`<name>` of this owner, or
`<owner>/<name>`), those instead (`gh variable ... --repo <owner>/<name>`); with `org`, all the private
ones of the organization. **A repository's own value wins over the organization's**, both ways: `on` in
some while the others run, or `off` in one that must keep its CI while the organization is paused.

**With `integration-branch` in a repository's record** there is nothing to pause: CI runs there only for a
promotion, a release or a run by hand, and its workflows do not read the variable. For such a repository,
say so, set nothing, and say that not promoting is what saves the minutes. When the script says
`ci=paused` there, a workflow still reads the variable: offer `/personal-rules:check ci`, which removes that.

## `on`

1. Which repositories obey: those whose `ci.yml` reads `vars.CI_PAUSED`. Here, the script says
   `not-migrated` after step 2. For `org`, look at each repository that is not archived:
   `gh repo list <org> --no-archived --limit 200 --json name,visibility`, then
   `gh api repos/<org>/<name>/contents/.github/workflows/ci.yml -H "Accept: application/vnd.github.raw"`.
   The same for `.github/personal-rules.yml` tells which have an `integration-branch`.
2. Set it:
   - a repository: `gh variable set CI_PAUSED --body on`;
   - `org`: `gh variable set CI_PAUSED --org <org> --visibility private --body on`. Private
     repositories are the ones that pay for standard runners; public ones keep their CI. This needs the
     scope `admin:org`. Without it, give the user `gh auth refresh -h github.com -s admin:org` to run,
     or the page `https://github.com/organizations/<org>/settings/variables/actions`. On GitHub Free,
     an organization's variables do not reach private repositories: set it on each one instead.
3. Runs that started before go on, and cost: list them (`gh run list --status in_progress`, and
   `queued`), and cancel the ones of `CI` that the user agrees to. Never a release.
4. Report: what is paused, which repositories do not obey yet (`/personal-rules:check ci` in each adds
   it), which have an integration branch and so ignore it, and what still runs: releases, runs by hand, and workflows of the repository's own that do not
   read the variable.

## `off`

1. `gh variable delete CI_PAUSED` (with `--org <org>` for the organization; a repository with a value of
   its own keeps that: name each one). For a repository whose organization is paused, deleting is
   not enough: `gh variable set CI_PAUSED --body off`. Then run the script again: `ci=running`.
2. What was merged meanwhile was tested on few systems. Say since when (`updated_at` of the variable,
   read before deleting it: `gh api repos/{owner}/{repo}/actions/variables/CI_PAUSED`), and offer
   one full run on master: `gh workflow run ci.yml --ref master`. It costs minutes, so ask first.
3. Open pull requests passed without tests: each is tested at its next push, or when its label changes.
   List them (`gh pr list`), so that none merges on the skipped result.
