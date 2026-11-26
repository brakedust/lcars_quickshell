#!/usr/bin/env bash
# Make screen-sized copies of the wallpapers for the shell to load.
#
# The repo copies are up to 7680 px; decoding one costs ~200 MB of RAM. This
# writes copies that just cover the target size (default 3840x2160, i.e. 4K)
# plus the manifest into $XDG_CACHE_HOME/lcars/wallpapers. Up-to-date copies
# are skipped, so it's safe to run repeatedly.
#
# Usage: wallpapers/prescale.sh [--size WxH] [--force] [--quiet]
set -euo pipefail

SRC_DIR="$(cd "$(dirname "$0")" && pwd)"
OUT_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/lcars/wallpapers"
SIZE=3840x2160; FORCE=0; QUIET=0
while [ $# -gt 0 ]; do
  case "$1" in
    --size) SIZE="$2"; shift ;;
    --force) FORCE=1 ;;
    --quiet|-q) QUIET=1 ;;
    -h|--help) sed -n '2,9p' "$0"; exit 0 ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
  shift
done
say() { [ "$QUIET" = 1 ] || echo "$@"; }

mkdir -p "$OUT_DIR"
made=0; skipped=0
while IFS= read -r file; do
  src="$SRC_DIR/$file"; dst="$OUT_DIR/$file"
  if [ "$FORCE" = 0 ] && [ -e "$dst" ] && [ "$dst" -nt "$src" ]; then skipped=$((skipped + 1)); continue; fi
  # "WxH^" = scale until the image *covers* WxH; ">" = only ever shrink.
  say "run: magick $src -resize ${SIZE}^> -quality 88 $dst"
  magick "$src" -resize "${SIZE}^>" -quality 88 "$dst"
  made=$((made + 1))
done < <(python3 -c 'import json,sys; [print(i["file"]) for i in json.load(open(sys.argv[1]))["images"]]' "$SRC_DIR/wallpapers.json")
cp "$SRC_DIR/wallpapers.json" "$OUT_DIR/wallpapers.json"
say "prescale: $made written, $skipped up to date → $OUT_DIR"
