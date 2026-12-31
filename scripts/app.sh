#!/bin/sh
# Builds BloodyTerm.app from a compiled binary. macOS only.
#   scripts/app.sh build/bloodyterm build/BloodyTerm.app
set -eu
bin=$1
app=$2
root=$(cd "$(dirname "$0")/.." && pwd)
version=$(sed -n 's/^ *version: "\(.*\)"/\1/p' "$root/package.blood" | head -1)

rm -rf "$app/Contents/Resources/fonts" # No fonts from an earlier version.
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources/fonts"
cp "$bin" "$app/Contents/MacOS/bloodyterm"
chmod 755 "$app/Contents/MacOS/bloodyterm"
cp "$root"/assets/fonts/* "$app/Contents/Resources/fonts/"

# scripts/icon.sh draws it.
cp "$root/brand/bloodyterm.icns" "$app/Contents/Resources/bloodyterm.icns"

cat > "$app/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
    <key>CFBundleName</key><string>BloodyTerm</string>
    <key>CFBundleIdentifier</key><string>dev.bloodyterm.app</string>
    <key>CFBundleExecutable</key><string>bloodyterm</string>
    <key>CFBundleIconFile</key><string>bloodyterm</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$version</string>
    <key>CFBundleVersion</key><string>$version</string>
    <key>LSMinimumSystemVersion</key><string>15.0</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSLocalNetworkUsageDescription</key><string>BloodyTerm connects to the servers and equipment you choose on your network.</string>
    <key>NSAppleEventsUsageDescription</key><string>A program running in BloodyTerm wants to control another app.</string>
</dict></plist>
P
# Without a certificate the signature only lets Apple Silicon run it here; scripts/notarize.sh passes a real one.
# Both use the hardened runtime that Apple asks for, so a problem with it shows up before a release.
if [ -n "${BLOODYTERM_SIGN:-}" ]; then stamp=--timestamp; else stamp=--timestamp=none; fi
codesign --force --options runtime "$stamp" --entitlements "$root/scripts/entitlements.plist" --sign "${BLOODYTERM_SIGN:--}" "$app"
