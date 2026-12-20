- `queue-cleanup.yml`, a workflow for repositories with a merge queue: it cancels the runs that the
  queue abandons after a failure. `/personal-rules:merge-queue on` adds it, and `check` looks for it.
