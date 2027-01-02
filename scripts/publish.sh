#!/bin/sh
# Publishes a version that is already built: signs the list that the updates read, makes the release and checks what anybody downloads.
#   sh scripts/publish.sh VERSION COMMIT FOLDER NOTES
# FOLDER has the 8 files and nothing else. In NOTES, a line that says SUMAS becomes their SHA-256. Needs gh, and the key of the updates
# in ~/.bloodyterm-release/update.pem, or where BLOODYTERM_UPDATE_KEY says.
set -eu
version=$1 commit=$2
folder=$(cd "$3" && pwd)
notes=$(cd "$(dirname "$4")" && pwd)/$(basename "$4")
root=$(cd "$(dirname "$0")/.." && pwd)
key=${BLOODYTERM_UPDATE_KEY:-$HOME/.bloodyterm-release/update.pem}
repo=mchinchilla/BloodyTerm
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

cd "$folder"
for f in macos-arm64.dmg macos-universal.dmg windows-x64-setup.exe windows-arm64-setup.exe linux-x64.deb linux-arm64.deb linux-x64.AppImage linux-arm64.AppImage; do
    [ -f "BloodyTerm-$version-$f" ] || { echo "BloodyTerm-$version-$f is missing" >&2; exit 1; }
done
[ "$(ls | wc -l)" -eq 8 ] || { echo "There is something else in $folder" >&2; exit 1; }
grep -q SUMAS "$notes" || { echo "The notes have no SUMAS" >&2; exit 1; }
shasum -a 256 -- * > "$tmp/sums"
python3 "$root/scripts/update-index.py" "$version" "$key" "$tmp/BloodyTerm-update.txt" ./*
# The program itself has to accept it, before anybody reads it.
python3 - "$root/src/update.blood" "$key" <<'P'
import re, subprocess, sys, os
ssl = os.environ.get("OPENSSL") or next(p for p in ("/opt/homebrew/opt/openssl/bin/openssl", "/usr/local/opt/openssl/bin/openssl", "openssl") if p == "openssl" or os.path.exists(p))
pub = subprocess.run([ssl, "pkey", "-in", sys.argv[2], "-pubout", "-outform", "DER"], check=True, capture_output=True).stdout[-32:].hex()
if pub not in re.search(r"KEYS: .*?\n\]", open(sys.argv[1]).read(), re.S)[0]:
    raise SystemExit("The program does not accept this key")
P
python3 - "$notes" "$tmp/sums" "$tmp/notes.md" <<'P'
import sys
open(sys.argv[3], "w").write(open(sys.argv[1]).read().replace("SUMAS", open(sys.argv[2]).read().strip()))
P
gh release create "v$version" -R "$repo" --target "$commit" --draft --title "BloodyTerm $version" --notes-file "$tmp/notes.md" ./* "$tmp/BloodyTerm-update.txt" > /dev/null
gh release edit "v$version" -R "$repo" --draft=false --latest > /dev/null

mkdir "$tmp/got"
cd "$tmp/got"
for f in $(cut -c67- "$tmp/sums"); do curl -sfLO "https://github.com/$repo/releases/download/v$version/$f"; done
shasum -a 256 -c "$tmp/sums"
curl -sfL -o list "https://github.com/$repo/releases/latest/download/BloodyTerm-update.txt"
cmp list "$tmp/BloodyTerm-update.txt" || { echo "The list of the updates is not the signed one" >&2; exit 1; }
echo "The list of the updates is the signed one"
gh api "repos/$repo/git/ref/tags/v$version" --jq .object.sha
gh release view "v$version" -R "$repo" --json isDraft,url,assets -q '"\(.isDraft) \(.url) \(.assets|length)"'
