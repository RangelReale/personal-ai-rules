- The Android skill asks a standalone Android app (`language: android`) to commit a plain copy of
  its launcher icon at `docs/icon.png` (512×512, or `docs/icon.svg`), so tools outside Android can
  show it, and says how to make it from Android Studio's Image Asset wizard or the vector drawable.
  `/personal-rules:check` reports the file when it is missing or older than the launcher icon.
