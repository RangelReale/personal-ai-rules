- `/personal-rules:coordinate-prs` gets several open pull requests onto master, often each from its own
  session: it finds which ones conflict, proposes an order and asks once, then tells each session its
  place, queues them in turn, follows the queue and master, and says when each session can clean up.
- The always-on rules and `/personal-rules:mmp` leave merging to the session that coordinates.
