#!/bin/sh
# Makes the two macOS disk images, signed and notarized, so they open without warnings:
#   build/release/BloodyTerm-VERSION-macos-arm64.dmg        Apple Silicon
#   build/release/BloodyTerm-VERSION-macos-universal.dmg    Apple Silicon and Intel
# It builds the program for both kinds of Mac. Once, before the first time:
#   1. A "Developer ID Application" certificate: Xcode > Settings > Accounts > Manage Certificates (paid Apple Developer account).
#   2. xcrun notarytool store-credentials bloodyterm     asks for the account and keeps it in the keychain.
# BLOODYTERM_SIGN picks the certificate if there are several; BLOODYTERM_NOTARY is the name used in step 2.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
profile=${BLOODYTERM_NOTARY:-bloodyterm}
sign=${BLOODYTERM_SIGN:-}
if [ -z "$sign" ]; then
    found=$(security find-identity -v -p codesigning | sed -n 's/^ *[0-9]*) \([0-9A-F]*\) "Developer ID Application: .*/\1/p')
    [ -n "$found" ] || { echo "There is no \"Developer ID Application\" certificate in the keychain. See the start of this script." >&2; exit 1; }
    [ "$(echo "$found" | wc -l)" -eq 1 ] || { echo "There are several Developer ID certificates: choose one with BLOODYTERM_SIGN." >&2; exit 1; }
    sign=$found
fi
xcrun notarytool history --keychain-profile "$profile" >/dev/null || { echo "Run first: xcrun notarytool store-credentials $profile" >&2; exit 1; }

version=$(sed -n 's/^ *version: "\(.*\)"/\1/p' "$root/package.blood" | head -1)
out=$root/build/release
mkdir -p "$out"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# Any 64-bit Mac, not only ones like this one.
cd "$root"
BLOOD_CPU=generic blood build bloodyterm.main --target aarch64-apple-darwin -o "$tmp/arm64"
BLOOD_CPU=generic blood build bloodyterm.main --target x86_64-apple-darwin -o "$tmp/x86_64"
lipo -create "$tmp/arm64" "$tmp/x86_64" -output "$tmp/universal"

# notarize FILE: waits for Apple's answer.
notarize() {
    xcrun notarytool submit "$1" --keychain-profile "$profile" --wait --output-format plist > "$1.plist" || true
    state=$(plutil -extract status raw "$1.plist" 2>/dev/null || echo "no answer")
    [ "$state" = Accepted ] && return
    echo "Apple did not accept $(basename "$1"): $state" >&2
    id=$(plutil -extract id raw "$1.plist" 2>/dev/null) && xcrun notarytool log "$id" --keychain-profile "$profile" >&2
    return 1
}

# image KIND: the app and the image each carry their own ticket, so both open without a network.
image() {
    kind=$1
    dir=$tmp/$kind-image
    mkdir "$dir"
    BLOODYTERM_SIGN=$sign sh "$root/scripts/app.sh" "$tmp/$kind" "$dir/BloodyTerm.app"
    codesign --verify --strict --deep "$dir/BloodyTerm.app"
    ditto -c -k --keepParent "$dir/BloodyTerm.app" "$tmp/$kind.zip"
    notarize "$tmp/$kind.zip"
    xcrun stapler staple -q "$dir/BloodyTerm.app"
    ln -s /Applications "$dir/Applications"
    dmg=$out/BloodyTerm-$version-macos-$kind.dmg
    hdiutil create -quiet -ov -volname BloodyTerm -srcfolder "$dir" -fs HFS+ -format ULMO "$tmp/$kind.dmg"
    codesign --sign "$sign" --timestamp "$tmp/$kind.dmg"
    notarize "$tmp/$kind.dmg"
    xcrun stapler staple -q "$tmp/$kind.dmg"
    spctl --assess --type open --context context:primary-signature "$tmp/$kind.dmg"
    mv -f "$tmp/$kind.dmg" "$dmg"
    echo "Ready: $dmg"
}
image arm64 & one=$!
image universal & two=$!
wait $one; wait $two
