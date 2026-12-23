- With an integration branch, `untested.d/` lists what each pull request could not test, by system. `mmp`
  writes it, and `/personal-rules:promote` uses it to recommend which systems CI tests, then removes what
  was tested. The rest stays for the next promotion. New: `scripts/untested.sh` and the template of
  `untested.d/README.md`. An existing repository adds that file with `/personal-rules:check`.
