- Merge queue runs test every platform, not only Linux, and the queue waits up to 120 minutes for them.
- The Go and Rust CI templates run Windows and macOS in the full matrix; iOS and `other` components
  wait for a full run unless their own paths changed.
