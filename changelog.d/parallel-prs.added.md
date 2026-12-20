- The always-on rules say when to stack a pull request on an open one: only when the two change the
  same files. `/personal-rules:mmp` merges a stacked one only after the one below it.
- With the merge queue, a repository may leave the quick tier empty, so pull requests build only the
  platforms whose own code changed. `reference/features.md` has the edits, and `check` accepts them.
