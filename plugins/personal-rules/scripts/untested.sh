#!/usr/bin/env bash
# What merged into the integration branch without a test (untested.d/<name>.md), for the promotion.
#
#   untested.sh check               validate file names and content
#   untested.sh list [<system>...]  one line per entry: <system><tab><file><tab><text>
#   untested.sh clear <system>...   remove the entries of these systems, and the files left empty;
#                                   prints what it removed, as `list` does
#
# Run from the repository root. An entry is a bullet that starts with its system,
# "- windows: <text>"; indented lines continue it. Systems: linux, windows, macos, android, ios,
# sanitizers, manual (what only a person can check), and the names of the components in
# .github/personal-rules.yml. `clear` refuses manual: delete such an entry by hand once it is done.
set -euo pipefail

dir=untested.d
record=.github/personal-rules.yml

known() {
  printf '%s\n' linux windows macos android ios sanitizers manual
  if [ -f "$record" ]; then
    sed -n '/^components:/,$s/^[[:space:]]*- name:[[:space:]]*["'\'']\{0,1\}\([A-Za-z0-9_-]*\).*/\1/p' "$record"
  fi
}

files() {
  find "$dir" -maxdepth 1 -type f -name '*.md' ! -name README.md 2>/dev/null | LC_ALL=C sort
}

check() {
  local status=0 f names
  names=$(known | tr '\n' ' ')
  while IFS= read -r f; do
    [ -z "$f" ] && continue
    if [[ ! "${f##*/}" =~ ^[A-Za-z0-9._-]+\.md$ ]]; then
      echo "$f: name it <branch>.md, with letters, digits, dots, dashes and underscores" >&2
      status=1
    fi
    awk -v file="$f" -v names="$names" '
      function bad(text) { print file ":" NR ": " text > "/dev/stderr"; wrong = 1 }
      BEGIN { n = split(names, list, " "); for (i = 1; i <= n; i++) ok[list[i]] = 1 }
      { sub(/\r$/, "") }
      /^[[:space:]]*$/ { next }
      /^- [A-Za-z0-9_-]+:/ {
        name = $0; sub(/^- /, "", name); text = name
        sub(/:.*/, "", name); sub(/^[^:]*:[[:space:]]*/, "", text)
        entries++
        if (!(name in ok)) bad("unknown system \"" name "\"; use one of: " names)
        if (text == "") bad("say what was not tested, and what to look at")
        next
      }
      /^[[:space:]]/ && entries { next }
      { bad("start each entry with its system: \"- windows: <what was not tested>\"") }
      END { if (!entries && !wrong) { print file ": no entry; delete the file" > "/dev/stderr"; wrong = 1 }
            exit wrong }
    ' "$f" || status=1
  done < <(files)
  return $status
}

# Prints the entries of file $1 whose system is in $2 (a list with a space around each name; empty: all).
entries() {
  awk -v file="$1" -v want="$2" '
    function flush() { if (name != "" && (want == "" || index(want, " " name " "))) print name "\t" file "\t" text }
    { sub(/\r$/, "") }
    /^- [A-Za-z0-9_-]+:/ {
      flush(); name = $0; sub(/^- /, "", name); text = name
      sub(/:.*/, "", name); sub(/^[^:]*:[[:space:]]*/, "", text); next
    }
    /[^[:space:]]/ { line = $0; sub(/^[[:space:]]+/, "", line); text = text " " line }
    END { flush() }
  ' "$1"
}

list() {
  local want="" f
  if [ $# -gt 0 ]; then want=" $* "; fi
  while IFS= read -r f; do
    [ -z "$f" ] && continue
    entries "$f" "$want"
  done < <(files) | LC_ALL=C sort -s -t "$(printf '\t')" -k1,1
}

clear_systems() {
  local name f tmp names
  # Not `known | grep -q`: grep stops at the first match, and pipefail then takes known's broken pipe
  # for a failure.
  names=" $(known | tr '\n' ' ')"
  for name in "$@"; do
    if [ "$name" = manual ]; then
      echo "manual: only a person can check these; delete the entry by hand once it is done" >&2; exit 2
    fi
    [[ "$names" == *" $name "* ]] || { echo "unknown system \"$name\"" >&2; exit 2; }
  done
  check
  list "$@"
  tmp=$(mktemp)
  while IFS= read -r f; do
    [ -z "$f" ] && continue
    [ -z "$(entries "$f" " $* ")" ] && continue
    awk -v drop=" $* " '
      /^- [A-Za-z0-9_-]+:/ {
        name = $0; sub(/^- /, "", name); sub(/:.*/, "", name)
        skip = index(drop, " " name " ") > 0
      }
      !skip { print }
    ' "$f" > "$tmp"
    if grep -q '[^[:space:]]' "$tmp"; then cat "$tmp" > "$f"; else rm -- "$f"; fi
  done < <(files)
  rm -f "$tmp"
}

case "${1:-}" in
  check) check && echo "untested.d OK" ;;
  list) shift; list "$@" ;;
  clear) shift; [ $# -gt 0 ] || { echo "usage: $0 clear <system>..." >&2; exit 2; }; clear_systems "$@" ;;
  *) echo "usage: $0 check | list [<system>...] | clear <system>..." >&2; exit 2 ;;
esac
