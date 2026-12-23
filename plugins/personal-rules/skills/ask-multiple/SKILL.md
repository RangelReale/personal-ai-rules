---
name: ask-multiple
description: Collect several asks before implementing any - the session keeps a numbered list, answers, asks questions, reads code and researches, but changes nothing until the user says to implement. Use when the user types /ask-multiple, or says that they have several things to ask, that more asks follow, or to wait and not implement yet.
argument-hint: "[first ask]"
---

# ask-multiple: collect the asks, implement when told

The user has several asks and gives them one message at a time. **Implement nothing until the user says
to start.** This holds for every message from now on, not only the next one. Text after the command is
the first ask; without it, say in one line that you are ready for the first one.

## While collecting

- **Every request is an ask for the list,** also when it is worded as an order ("fix the login", "implement
  a dark theme"), small or urgent. Do it at once only when the user says so for that ask ("do this one
  now"); then go on collecting.
- **Allowed:** reading code, searching, web research, commands that change nothing, read-only subagents,
  and trying something out in the scratchpad. Look into each ask as it comes, enough to find what is
  unclear, what it touches and whether it conflicts with another one.
- **Not allowed:** editing the project's files, creating a worktree or branch, committing, pushing, opening
  a pull request or issue, changing settings, and starting a session or subagent that does any of these.
- **Ask what you need to know** when the answer changes the result and the code does not give it. An
  answer to a question is not the word to start. The user may leave a question open and go on.
- **A question from the user** gets its answer now. It joins the list only if it asks for a change.
- **The user corrects, merges or drops asks** at any time: update the list, and keep the other numbers.

End each reply with the whole list, so that it survives a long conversation: one line per ask with its
number, what will be done, and any open question. Before it, say only what is new: what you found, a
conflict between asks, your questions. Do not offer to start after each ask.

If work was already under way when the user ran this, stop it, leave the files as they are, and say what
is changed so far.

## When the user says to start

The word to start is about the list: "implement", "go", "start", "do them all". "Implement <something new>"
is another ask. After "that's all", or when you are not sure, ask whether to start.

- **"Implement 1 and 3"** starts only those; the others stay on the list, and collecting goes on for them.
- Ask first about the open questions that block an ask. For the others, choose, and say what you chose.
- Then work by the usual rules (worktree, commits, merging by the repository's stage). Choose the order by
  what depends on what, not by the numbers, with at least one commit per ask. Unrelated asks may go in
  separate branches.
- Report by number: what was done for each ask, and what was not done or not tested.
