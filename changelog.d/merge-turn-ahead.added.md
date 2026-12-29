- The session that is next in line for the merge turn can test on top of the work that merges before it, and then
  merges without testing again. `build-queue --merge-ahead` names the commit once the tests of that work run, and
  `build-queue --merge-tested` says whether what would merge is what passed. `/personal-rules:mmp` does both. A hook
  refuses to push the other session's work before it merged.
- `build-queue --report` says how many merges needed no second run.
