#!/usr/bin/env bash
# Download the full-resolution originals of the wallpapers (4–40 MB each) into
# wallpapers/originals/ (gitignored). The repo itself keeps ≤ 6 MB copies.
#
# Usage: wallpapers/fetch.sh
set -euo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$DIR/originals"
python3 -c '
import json, sys
for i in json.load(open(sys.argv[1]))["images"]:
    site = i["source"].split("/images/")[0]
    print(i["id"], f"{site}/media/archives/images/large/{i[\"id\"]}.jpg")
' "$DIR/wallpapers.json" | while read -r id url; do
  out="$DIR/originals/$id.jpg"
  if [ -e "$out" ]; then echo "skip $id (exists)"; continue; fi
  echo "run: curl -fsSL --retry 3 -o $out $url"
  curl -fsSL --retry 3 -o "$out" "$url"
done
