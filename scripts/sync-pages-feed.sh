#!/bin/sh
# Keep the GitHub Pages word feed in sync with the bundled catalog.
# Usage:
#   scripts/sync-pages-feed.sh          copy data/words.json -> docs/words.json
#   scripts/sync-pages-feed.sh --check  fail if the two files differ
set -eu

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/data/words.json"
DEST="$ROOT/docs/words.json"

if [ "${1:-}" = "--check" ]; then
  if [ ! -f "$DEST" ]; then
    echo "docs/words.json is missing. Run scripts/sync-pages-feed.sh" >&2
    exit 1
  fi
  if ! cmp -s "$SRC" "$DEST"; then
    echo "docs/words.json is out of sync with data/words.json. Run scripts/sync-pages-feed.sh" >&2
    exit 1
  fi
  echo "docs/words.json matches data/words.json"
  exit 0
fi

mkdir -p "$ROOT/docs"
cp "$SRC" "$DEST"
echo "Copied data/words.json to docs/words.json"
