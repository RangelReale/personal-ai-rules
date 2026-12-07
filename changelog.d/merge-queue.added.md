- `/personal-rules:merge-queue on|off` turns GitHub's merge queue on or off for an established
  repository, recorded as `merge-queue` in `.github/personal-rules.yml`. With the queue on, `mmp`
  and `release` add the pull request to the queue and wait for GitHub to merge it.
- The CI templates run on `merge_group`, and `changes.yml` compares a merge queue run with its
  group's base, so it builds like a pull request.
