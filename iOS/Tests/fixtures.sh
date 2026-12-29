#!/bin/sh
set -eu
folder=$(mktemp -d "${TMPDIR:-/tmp}/Shelf.XXXXXX")
mkdir -p "$folder/Movies" "$folder/TV/Estuary/Season 1"
ffmpeg -loglevel error -f lavfi -i testsrc2=size=640x360:rate=24 -t 18 -an -c:v libx264 -pix_fmt yuv420p "$folder/Movies/Sundrift (2024).mp4"
for episode in 01 02; do
  cp "$folder/Movies/Sundrift (2024).mp4" "$folder/TV/Estuary/Season 1/Estuary S01E$episode.mp4"
done
ffmpeg -loglevel error -f lavfi -i color=c=teal:s=300x450 -frames:v 1 -threads 1 "$folder/TV/Estuary/poster.jpg"
touch "$folder/Movies/Unsupported.mkv" "$folder/Movies/Invalid.mov"
echo "$folder"
