#!/bin/zsh
set -euo pipefail

project_root="${0:A:h:h}"
source_image="${1:-$project_root/Resources/NetMergeStudio/AppIcon.png}"
output_dir="$project_root/Resources/NetMergeStudio/Assets.xcassets/AppIcon.appiconset"
icon_work=$(mktemp -d "/tmp/netmerge-appicon.XXXXXX")
rgba_source="$icon_work/AppIcon-rgba.png"
if [[ "${KEEP_ICON_WORK:-0}" != "1" ]]; then
    trap 'rm -rf "$icon_work"' EXIT
fi

mkdir -p "$output_dir"
ffmpeg -v error -y -i "$source_image" -vf format=rgba "$rgba_source"
sips -z 16 16 "$rgba_source" --out "$output_dir/icon_16x16.png" >/dev/null
sips -z 32 32 "$rgba_source" --out "$output_dir/icon_16x16@2x.png" >/dev/null
sips -z 32 32 "$rgba_source" --out "$output_dir/icon_32x32.png" >/dev/null
sips -z 64 64 "$rgba_source" --out "$output_dir/icon_32x32@2x.png" >/dev/null
sips -z 128 128 "$rgba_source" --out "$output_dir/icon_128x128.png" >/dev/null
sips -z 256 256 "$rgba_source" --out "$output_dir/icon_128x128@2x.png" >/dev/null
sips -z 256 256 "$rgba_source" --out "$output_dir/icon_256x256.png" >/dev/null
sips -z 512 512 "$rgba_source" --out "$output_dir/icon_256x256@2x.png" >/dev/null
sips -z 512 512 "$rgba_source" --out "$output_dir/icon_512x512.png" >/dev/null
sips -z 1024 1024 "$rgba_source" --out "$output_dir/icon_512x512@2x.png" >/dev/null

echo "$output_dir"
