#!/bin/sh
# Signs BloodyTerm.app with a Developer ID, has Apple notarize it and leaves a zip that opens without warnings.
#   scripts/notarize.sh build/bloodyterm
# Once, before the first time:
#   1. A "Developer ID Application" certificate: Xcode > Settings > Accounts > Manage Certificates (paid Apple Developer account).
#   2. xcrun notarytool store-credentials bloodyterm     asks for the account and keeps it in the keychain.
# BLOODYTERM_SIGN picks the certificate if there are several; BLOODYTERM_NOTARY is the name used in step 2.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
bin=${1:-$root/build/bloodyterm}
profile=${BLOODYTERM_NOTARY:-bloodyterm}
sign=${BLOODYTERM_SIGN:-}
[ -x "$bin" ] || { echo "There is no program in $bin: build it first." >&2; exit 1; }
if [ -z "$sign" ]; then
    found=$(security find-identity -v -p codesigning | sed -n 's/^ *[0-9]*) \([0-9A-F]*\) "Developer ID Application: .*/\1/p')
    [ -n "$found" ] || { echo "There is no \"Developer ID Application\" certificate in the keychain. See the start of this script." >&2; exit 1; }
    [ "$(echo "$found" | wc -l)" -eq 1 ] || { echo "There are several Developer ID certificates: choose one with BLOODYTERM_SIGN." >&2; exit 1; }
    sign=$found
fi
xcrun notarytool history --keychain-profile "$profile" >/dev/null || { echo "Run first: xcrun notarytool store-credentials $profile" >&2; exit 1; }

out=$root/build/release
app=$out/BloodyTerm.app
mkdir -p "$out"
rm -rf "$app"
BLOODYTERM_SIGN=$sign sh "$root/scripts/app.sh" "$bin" "$app"
codesign --verify --strict --deep "$app"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
ditto -c -k --keepParent "$app" "$tmp/BloodyTerm.zip"
xcrun notarytool submit "$tmp/BloodyTerm.zip" --keychain-profile "$profile" --wait --output-format plist > "$tmp/answer.plist" || true
state=$(plutil -extract status raw "$tmp/answer.plist" 2>/dev/null || echo "no answer")
if [ "$state" != Accepted ]; then
    echo "Apple did not accept it: $state" >&2
    id=$(plutil -extract id raw "$tmp/answer.plist" 2>/dev/null) && xcrun notarytool log "$id" --keychain-profile "$profile" >&2
    exit 1
fi
# With the ticket inside, it also opens without a network.
xcrun stapler staple "$app"
spctl --assess --type execute --verbose "$app"
version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
zip=$out/BloodyTerm-$version-$(uname -m).zip
rm -f "$zip"
ditto -c -k --keepParent "$app" "$zip"
echo "Ready: $zip"
