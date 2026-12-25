- Heavy commands, such as builds and test suites, can take turns on a computer, over all its sessions, worktrees and
  repositories. It is opt-in for each computer (`/personal-rules:build-queue on [places]`, one command at a time
  by default) and for each repository (`/personal-rules:build-queue repository`, a list in
  `.github/personal-rules.yml`). A session puts `build-queue` in front of such a command, and a hook refuses it
  without. Because the plugin now has a `bin/` folder, claude.ai and Cowork do not install it; Claude Code does.
