#!/usr/bin/env bash
# Look up D2 hosted icons (icons.d2lang.com). The catalog is references/icons.txt.
#   icon.sh search <term...>   matching catalog paths (case-insensitive, all terms)
#   icon.sh url <path>         the URL to put after `icon:` in a .d2 file
#   icon.sh fetch <path> [dir] download to dir (default ./icons), print the local path
set -euo pipefail
cat="$(dirname "$0")/../references/icons.txt"
base=https://icons.terrastruct.com
enc() { python3 -c 'import sys,urllib.parse as u;print(u.quote(sys.argv[1]))' "$1"; }
case "${1:-}" in
  search) shift; out=$(cat "$cat"); for t in "$@"; do out=$(grep -i -- "$t" <<<"$out" || true); done; echo "$out" ;;
  url)    echo "$base/$(enc "$2")" ;;
  fetch)  d="${3:-./icons}"; mkdir -p "$d"; f="$d/$(basename "$2")"
          curl -fsSL -m 20 -o "$f" "$base/$(enc "$2")"; echo "$f" ;;
  *) sed -n '2,6p' "$0"; exit 1 ;;
esac
