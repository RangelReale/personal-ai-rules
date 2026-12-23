- A repository with an integration branch no longer reads `CI_PAUSED`, so a promotion needs no change of a
  variable before or after it. A pause there would also have let an untested pull request into `master`. In
  an existing repository, `/personal-rules:check ci` removes the condition. Other repositories can still be
  paused as before.
- `/personal-rules:promote` opens its pull request so that CI starts once, instead of once more for each label.
