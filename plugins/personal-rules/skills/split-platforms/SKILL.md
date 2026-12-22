---
name: split-platforms
description: Move code that only one platform compiles out of shared files into files or folders of its own (Rust cfg items, Go runtime.GOOS branches, C++ #ifdef _WIN32, CMake if(WIN32)), without changing behaviour, then add or refresh the platforms path rules in ci.yml so tiered CI runs a platform when its own files change. Use when asked to put platform-specific code in separate files or folders, to split platform code, or to make CI's platform rules able to tell which platform a change affects.
argument-hint: "[paths or component names to limit the survey]"
disable-model-invocation: true
---

# Move platform code into files of its own

The reference is [reference/features.md](../../reference/features.md)
(`${CLAUDE_PLUGIN_ROOT}/reference/features.md`, feature `ci`: "Platform code in files of its own"
says what moves and what stays, "Path rules" how the `platforms` lines are written). Load the
language skill of each part you change; it holds that language's pattern.

1. Read `.github/personal-rules.yml` (main language, components, `features`, `custom`) and the
   repository's `CLAUDE.md` for its check and build commands. A repository built for one platform
   has nothing to split: say so and stop. Without the record, survey it as the reference says and
   continue after the user confirms the guess.
2. Survey the main language at the root and each component's `path` (or only the argument's
   paths) for platform code inside shared files, as the reference defines it. Starting points
   (then read each hit; a file selected whole by its parent or its name, or a crate or folder that
   only one platform builds, such as a component's, is already split):
   - Rust: `git grep -nE '#\[cfg(_attr)?\(.*\b(windows|unix|target_os|target_family|target_vendor|target_env)\b' -- '*.rs'`
   - Go: `git grep -nE 'runtime\.(GOOS|GOARCH)' -- '*.go'`
   - C, C++, Objective-C: `git grep -nE '^\s*#\s*(if|ifdef|ifndef|elif).*(_WIN32|_WIN64|__APPLE__|__linux__|__ANDROID__|__unix__|TARGET_OS_|Q_OS_)' -- '*.c' '*.cc' '*.cpp' '*.h' '*.hpp' '*.m' '*.mm'`
   - CMake: `git grep -nE '^\s*(else)?if\s*\(.*\b(WIN32|APPLE|ANDROID|IOS|UNIX|MSVC|CMAKE_SYSTEM_NAME)\b' -- '*CMakeLists.txt' '*.cmake'`
3. Show one table: file and lines, the condition, the platforms it means (`unix` is Linux, macOS,
   iOS and Android; `target_vendor = "apple"` is macOS and iOS), the proposed new file or folder,
   and the `platforms` line each new file goes on. List what stays, with the reason (a `cfg!()`
   expression, a test gate, a small example, a move that would cost more than it saves). Ask which
   to move: all, a list, or none. **Change nothing before the answer.**
4. In a worktree, move the chosen code, crate by crate (or folder by folder). Pure moves: the same
   items, signatures, visibility and behaviour; only the selection changes (a `#[path]` module, a
   file the compiler picks by name, a CMake `if` that adds a source). Each platform file has the
   same API, with no-ops or stubs where a platform needs nothing, so call sites and public types
   carry no condition. With several crates or folders, give each to a subagent (at most 3 at a
   time, no two touching the same files, isolated as the always-on rules say, none committing);
   integrate, review and commit here. One commit per crate or folder, each built on this machine
   first:
   `refactor(<scope>): move platform code into files of its own`.
5. If the repository's `CLAUDE.md` does not say where platform code goes, add one line that does
   (for example: "Code only one platform compiles goes in `src/platform/<platform>.rs`, so CI's
   `platforms` rules can tell").
6. With `ci` in `features`, add or refresh the `platforms` rules (reference, "Path rules"): every
   file that only some platforms compile, new and old, on the line of each platform that compiles
   it; drop paths that no longer exist. A managed CI takes them in the `changes` job's
   `platforms:` input of `ci.yml`. A `custom` CI gets the same lists in its own change detection
   (a script's patterns, `dorny/paths-filter` filters), as an edit shown first; if its jobs do
   not use them, that is the tiered conversion (reference, "Converting an existing CI"): offer
   it. Check the result:
   - every path or pattern matches a tracked file (`git ls-files -- '<pattern>'`);
   - a `custom` script: copy its `run:` block into a throwaway git repository and dry-run it on
     sample changes (one per platform file, a file two platforms share, a shared file, a component
     file, a docs file), checking which jobs each turns on.
   Commit: `ci: list each platform's own files in the path rules`. Without `ci`, skip this step and
   say that `/personal-rules:add-ci` (or `establish`) writes the rules from these files.
7. Run the repository's own check and build commands (its `CLAUDE.md` Commands, the Taskfile),
   then compile each platform you can from here, for each part you changed:
   - Rust: `cargo clippy --workspace --all-targets --target <triple> -- -D warnings` for each
     target in `rustup target list --installed`; Android with `cargo ndk -t arm64-v8a clippy`.
   - Go: `GOOS=<os> GOARCH=<arch> CGO_ENABLED=0 go vet ./...` for each platform the release
     builds (Go cross-compiles without cgo).
   - C++: the host's preset only.
   A failure is a move that changed something: fix it before going on. A target whose build
   scripts need that platform's SDK or linker cannot be checked from here: count it as not
   compiled, not as a broken move.
8. Merge by the repository's stage (`/personal-rules:mmp`). A pull request that changes `ci.yml`
   runs every platform, so its CI compiles what you could not; otherwise, without a merge queue
   (which builds every platform anyway, except with `ci-mode: linux-first`), add the label `ci:full`.
9. Report: what moved where, the `platforms` lines, the commands that passed, and plainly which
   platforms were not compiled locally (they are checked only by CI).
