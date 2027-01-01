---
name: new-project
description: Set up a new repository with the personal rules - asks the language and the optional features, then writes the base files, the record and the chosen features. Use when starting a new project or repository.
argument-hint: "[name]"
disable-model-invocation: true
---

# New project

The reference for every file is [reference/features.md](../../reference/features.md)
(`${CLAUDE_PLUGIN_ROOT}/reference/features.md`).

1. Ask, in one call to your interactive question tool (`AskUserQuestion` / `ask_question`):
   - the main language: `android`, `rust`, `go`, `cpp` or `none` (it holds the version);
   - the components (multi-select, none by default): an Android app, an iOS app and/or another
     platform's port (`other`: a TV, a console) in their own folders, built on the main code. Then
     propose their folders (`apps/<name>-android` or `ports/android`, `ports/ios`,
     `ports/<platform>`), for Android the native library (`rust`/`go` from the main language), and
     for `other` the command that builds it;
   - the features (multi-select), with **release** and **changelog** preselected (listed first and
     marked recommended); `license` (MIT), `dependabot` and `ci` unselected. Say that `ci` normally
     waits until `/personal-rules:establish`;
   - the display name (the name people see, such as `My App`) and the one-line description. Propose a
     display name from the argument or the folder.
2. If the folder is not a git repository: `git init -b master`. If it has commits, this is not a
   new project: run `/personal-rules:check` instead and stop.
3. Write, in this order (work directly on `master` only for the very first commit of an empty
   repository; after that, use a worktree):
   - `.github/personal-rules.yml` from the template: `stage: early`, the display name, the language,
     the features, the components, `release-environment: release`, `version` = the plugin's version;
   - for each component, its folder and the gitignore lines for generated files (Android:
     `<path>/app/src/main/jniLibs/`);
   - the base items: `.gitignore`, `.gitattributes`, `.editorconfig`, `CLAUDE.md`, `README.md`;
   - each chosen feature, as the reference describes it.
4. Do not scaffold application code unless the user asks; when they do, follow the language skill.
5. Commit: `chore: set up the repository with personal-rules <version>`.
6. Ask whether to create the GitHub repository. Only on a yes, run
   `gh repo create <owner>/<name> --source . --push` with the visibility the user picks. Then, for
   `release` with an Android app (main or component): ask before creating the `release`
   environment limited to `v*` tags (commands in the reference, "release"), and list the secrets
   for the user to add to it, for example
   `gh secret set ANDROID_KEYSTORE_BASE64 --env release < keystore.b64` (also
   `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`).
7. Report the files written, the stage (`early`: merge locally, no CI), and that
   `/personal-rules:establish` switches to pull requests and CI when the code settles.
