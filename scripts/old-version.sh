#!/bin/sh
# Makes what scripts/update-test.ps1 and scripts/linux-update-test.py need: a program from before, that only trusts a key made here, and a
# folder with what GitHub would serve, signed with that key.
#   sh scripts/old-version.sh OUT FILE... -- what 'blood build' needs
# OUT/old.exe is the program and OUT/web the folder; FILE is the package of this version that the old one has to download.
set -eu
out=$1; shift
root=$(cd "$(dirname "$0")/.." && pwd)
version=$(sed -n 's/^ *version: "\(.*\)"/\1/p' "$root/package.blood" | head -1)
ssl=${OPENSSL:-openssl}
mkdir -p "$out/web/latest/download" "$out/web/download/v$version"
while [ $# -gt 0 ] && [ "$1" != -- ]; do cp "$1" "$out/web/download/v$version/"; shift; done
[ $# -gt 0 ] && shift
"$ssl" genpkey -algorithm ed25519 -out "$out/key.pem"
key=$("$ssl" pkey -in "$out/key.pem" -pubout -outform DER | tail -c 32 | od -An -tx1 | tr -d ' \n')
OPENSSL=$ssl "${PYTHON:-python3}" "$root/scripts/update-index.py" "$version" "$out/key.pem" "$out/web/latest/download/BloodyTerm-update.txt" "$out/web/download/v$version"/*
rm "$out/key.pem"
# A copy of the source with another version and that key.
src=$out/src
mkdir -p "$src"
cp -R "$root/package.blood" "$root/package.lock" "$root/src" "$root/native" "$root/brand" "$src/"
was=$(sed -n '/^pub const KEYS/,/^]/s/^ *"\(.*\)",$/\1/p' "$src/src/update.blood" | head -1)
for f in package.blood src/about.blood; do sed "s/\"$version\"/\"0.1.1\"/" "$src/$f" > "$src/f" && mv "$src/f" "$src/$f"; done
sed "s/$was/$key/" "$src/src/update.blood" > "$src/f" && mv "$src/f" "$src/src/update.blood"
grep -q "$key" "$src/src/update.blood" && grep -q '"0.1.1"' "$src/src/about.blood"
cd "$src"
blood pkg fetch
blood build bloodyterm.main "$@" -o ../old.exe
cd ..
rm -rf src
