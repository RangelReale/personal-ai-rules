- `/personal-rules:split-platforms` moves code that only one platform compiles out of shared files
  (Rust `#[cfg]`, Go `runtime.GOOS`, C++ `#ifdef _WIN32`, CMake `if(WIN32)`) into files of its
  own, without changing behaviour, then refreshes the `platforms` path rules and says which
  platforms it could not compile locally.
