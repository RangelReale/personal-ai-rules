- While CI is paused, a repository with an integration branch no longer asks for the Linux tests in Docker
  or the sanitizers on each change. The promotion tests Linux, and `untested.d/` lists what else is left.
  Other repositories keep the old rule.
