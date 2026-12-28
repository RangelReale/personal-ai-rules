- One worktree at a time can test and merge, so that sessions do not test again after each other's merges. It is
  opt-in for each repository (`/personal-rules:build-queue merge-turn on`, `merge-turn: true` in
  `.github/personal-rules.yml`), for stage `early` or with an integration branch, on a computer whose build queue is
  on. `/personal-rules:mmp` takes the turn with `build-queue --merge-turn` and gives it back with
  `build-queue --merge-done`. The commands of the worktree that has it go before others that wait, and a hook refuses
  `gh pr merge` without it.
- `build-queue --report [days]` says how long commands waited and ran, how often they failed, and how often they ran
  again after they had passed.
