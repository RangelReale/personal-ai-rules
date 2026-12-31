---
name: rust
description: Build and code rules for Rust projects and Cargo workspaces. Use when working in a repository with Cargo.toml or rust-toolchain.toml, or when creating, building, testing, linting or releasing Rust code.
---

# Rust rules

## Toolchain and workspace

- Pin the toolchain exactly in `rust-toolchain.toml` (`channel = "1.98.1"`,
  `components = ["rustfmt", "clippy"]`), and set `rust-version` to the same version. A floating
  channel lets a new clippy lint fail CI on a branch that changed nothing. New projects use
  this version, as each other one takes up to 2 GB. Existing ones may stay on an older version until
  the user asks to move them, in a change of its own. A project may use a newer one for a feature
  that it needs, named in a comment beside it.
- Edition 2024. The version lives once, in `[workspace.package] version`; member crates use
  `version.workspace = true`. Set `publish = false` unless a crate is published.
- Workspace lints in `[workspace.lints]` (`unsafe_code = "deny"`, `missing_docs = "warn"`,
  `clippy::todo = "warn"`); each crate has `[lints] workspace = true`.
- `[profile.release]`: `lto = "thin"`, `codegen-units = 1`. Give heavy dependencies `opt-level = 2`
  in the dev profile when debug builds are too slow to use.
- `rustfmt.toml`: `max_width = 100`.
- Commit `Cargo.lock` for applications.

## Check a change

Run what CI runs (`rust-ci.yml`), all three must pass:

```sh
cargo fmt --all --check
cargo clippy --workspace --all-targets --locked -- -D warnings
cargo test --workspace --locked
```

Fix clippy warnings; do not `#[allow]` them without a comment saying why.

## Code

- Errors: `thiserror` in libraries, `anyhow` (with context) in binaries.
- Platform code goes in files of its own, so CI's `platforms` rules see it: one
  `#[cfg(windows)] #[path = "platform/windows.rs"] mod platform;` line per platform plus a
  `#[cfg(not(any(...)))]` fallback, each with the same API (no-ops or stubs where a platform needs
  nothing), so call sites carry no `cfg`. A `#[path]` in `src/foo.rs` resolves from `src/`.

## Android and iOS apps on the workspace

Rust is the main language; the apps are components in their own folders (`apps/<name>-android`,
`ports/android`, `ports/ios`), listed under `components:` in `.github/personal-rules.yml`.

- Expose the library to the apps through thin FFI crates: a `cdylib` for Android and a
  `staticlib` for iOS, either one shim crate per platform (`<name>-android`, `<name>-ios`) or one
  `<name>-ffi` crate with both types. Keep platform glue out of the core crates.
- The apps follow the workspace version; they hold none of their own.
- Changing the FFI surface means building the apps too (load the `android` skill for the Android
  app; the iOS specifics are in the repository's `CLAUDE.md`).

## Releases

- A release changes only `[workspace.package] version`, the workspace crates' entries in
  `Cargo.lock` (refresh with `cargo metadata --format-version 1 > /dev/null`) and the changelog.
  CI sees that as a version-only change and skips the builds.
- The release fails unless the tag is `v<workspace version>` (`release-check.yml`).
- Licence: MIT, in `LICENSE` and `license = "MIT"` in `[workspace.package]`.
