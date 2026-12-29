#!/bin/bash
# Downloads the openly licensed starter videos and converts them to 4K HEVC.
# Credits and licences: docs/VIDEO_CREDITS.md. Needs ffmpeg.
set -euo pipefail
out="${1:-$HOME/Movies/Lively Starter Videos}"
mkdir -p "$out"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
base="https://commons.wikimedia.org/wiki/Special:FilePath"
while IFS='|' read -r name file; do
    [ -s "$out/$name.mp4" ] && continue
    echo "Getting $name..."
    curl -fsSL -A "lively-starter-videos/1.0" -o "$tmp/in.webm" "$base/$file"
    ffmpeg -nostdin -loglevel error -y -i "$tmp/in.webm" -t 40 -an -vf scale=3840:-2 \
        -pix_fmt yuv420p -c:v hevc_videotoolbox -b:v 12M -tag:v hvc1 -movflags +faststart "$out/$name.mp4"
    sleep 3
done <<'LIST'
Colorado River Aerial|Aerial%20views%20of%20the%20Two%20Rivers%20Park%20and%20Colorado%20River%20at%20Glenwood%20Springs%2C%20Colorado%2C%20USA.webm
Canyon Rapids|Colorado%20River%20from%20the%20California%20Zephyr%20-%20June%202022%20-%20Sarah%20Stierch.webm
Forest Creek|Koayu%20river%20-%20summer%20day%20-%202024%20July%2028.webm
Paris Canal|Paris%2C%20river%20Seine102817.webm
Snow Road|Aerial%20views%20of%20a%20car%20driving%20in%20snow%20through%20a%20forest.webm
Belarus Forest|Aerial%20views%20of%20a%20forest%20in%20Belarus.webm
LIST
echo "Done. Add them from Lively > Library: $out"
