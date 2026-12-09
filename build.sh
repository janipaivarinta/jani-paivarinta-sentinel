#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="${1:-build/Jani Päivärinta Sentinel.app}"
resources="$app/Contents/Resources"
mkdir -p "$app/Contents/MacOS" "$resources" build
cp Info.plist "$app/Contents/Info.plist"
cp LICENSE "$resources/LICENSE"
cp Assets/NOTICE.md "$resources/LOGO-NOTICE.md"
for language in en fi; do
    mkdir -p "$resources/$language.lproj"
    cp "Resources/$language.lproj/Localizable.strings" "$resources/$language.lproj/"
done

logo="Assets/jani-paivarinta-sentinel.png"
if [[ "${SENTINEL_WITH_LOGO:-1}" == 1 && -f "$logo" ]]; then
    icon_dir="$(mktemp -d "$PWD/build/icon.XXXXXX")"
    trap 'rm -rf "$icon_dir"' EXIT
    sips -z 512 512 "$logo" --out "$icon_dir/AppIcon.png" >/dev/null
    sips -s format icns "$icon_dir/AppIcon.png" --out "$resources/AppIcon.icns" >/dev/null
    /usr/libexec/PlistBuddy -c 'Add :CFBundleIconFile string AppIcon.icns' "$app/Contents/Info.plist"
else
    rm -f "$resources/AppIcon.icns"
fi

swiftc -module-cache-path "$PWD/build/ModuleCache" -O -swift-version 6 \
    -target arm64-apple-macosx13.0 Localization.swift Scanner.swift main.swift \
    -o "$app/Contents/MacOS/Sentinel"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
