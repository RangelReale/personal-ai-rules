- `/personal-rules:release <name>` releases a part of a repository that has versions and tags of its own,
  such as `my-app/v1.2.0`. The record lists these parts in `other-releases`, and `check` looks at them.
  Without a name, the command asks which one to release.
