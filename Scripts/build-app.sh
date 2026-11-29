#!/bin/zsh
set -euo pipefail

project_root="${0:A:h:h}"
configuration="${CONFIGURATION:-release}"
output_dir="$project_root/build"
app_dir="$output_dir/NetMerge Studio.app"
cache_root="${TMPDIR:-/tmp}/netmergestudio-build-cache"

cd "$project_root"
SWIFTPM_MODULECACHE_OVERRIDE="$cache_root/swiftpm" \
CLANG_MODULE_CACHE_PATH="$cache_root/clang" \
swift build --disable-sandbox -c "$configuration" --arch arm64 --arch x86_64

bin_dir=$(SWIFTPM_MODULECACHE_OVERRIDE="$cache_root/swiftpm" CLANG_MODULE_CACHE_PATH="$cache_root/clang" swift build --disable-sandbox -c "$configuration" --show-bin-path)
mkdir -p "$app_dir/Contents/MacOS" "$app_dir/Contents/Resources"
cp "$project_root/Resources/NetMergeStudio/Info.plist" "$app_dir/Contents/Info.plist"
xcrun actool "$project_root/Resources/NetMergeStudio/Assets.xcassets" \
    --compile "$app_dir/Contents/Resources" \
    --platform macosx \
    --minimum-deployment-target 14.0 \
    --app-icon AppIcon \
    --output-partial-info-plist "$output_dir/asset-info.plist" >/dev/null
cp "$bin_dir/NetMergeStudio" "$app_dir/Contents/MacOS/NetMergeStudio"
cp "$bin_dir/NetMergePrivilegedHelper" "$app_dir/Contents/MacOS/NetMergePrivilegedHelper"
chmod 755 "$app_dir/Contents/MacOS/NetMergeStudio" "$app_dir/Contents/MacOS/NetMergePrivilegedHelper"
codesign --force --deep --sign - "$app_dir"
echo "$app_dir"
