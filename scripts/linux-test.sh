#!/bin/sh
# Installs the program that is in `build`, opens it on a virtual screen and types in it. For a throwaway machine.
#   sh scripts/linux-test.sh SHOTS     leaves the screenshots in SHOTS
# Needs: xvfb xdotool imagemagick mesa-vulkan-drivers (a Vulkan driver that works without a video card).
set -eu
mkdir -p "$1"
shots=$(cd "$1" && pwd)
root=$(cd "$(dirname "$0")/.." && pwd)
export DISPLAY=:97 LC_ALL=C.UTF-8
BLOODYTERM_DATA=$(mktemp -d); export BLOODYTERM_DATA
mark=$BLOODYTERM_DATA/mark.txt
Xvfb :97 -screen 0 1280x800x24 >/dev/null 2>&1 & screen=$!
app=
trap 'kill $app $screen 2>/dev/null || true' EXIT
shot() { import -window root "$shots/$1.png"; }
fail() { shot failed; cat "$shots/app.log"; echo "$1" >&2; exit 1; }
sleep 2

mkdir -p "$HOME/.local/share/bloodyterm" "$HOME/.local/bin"
cp -R "$root/assets/fonts" "$HOME/.local/share/bloodyterm/"
"$root/build/bloodyterm" > "$shots/app.log" 2>&1 & app=$!
for i in $(seq 1 30); do xdotool search --name BloodyTerm >/dev/null 2>&1 && break; sleep 1; done
xdotool search --name BloodyTerm >/dev/null || fail 'The window did not open'
sleep 3
shot open

# The letters with accents go as keys of their own, as on a Spanish keyboard.
xdotool type --delay 40 'echo "works ma'
xdotool key --delay 40 ntilde a n aacute
xdotool type --delay 40 "\" > $mark"
xdotool key Return
for i in $(seq 1 15); do [ -s "$mark" ] && break; sleep 1; done
shot typed
[ "$(cat "$mark" 2>/dev/null)" = 'works mañaná' ] || fail "What was typed did not arrive: $(cat "$mark" 2>/dev/null)"
echo 'Typed text reached the shell, accents included'

xdotool key ctrl+comma
sleep 2
shot settings
xdotool key Escape
sleep 1
kill -0 $app || fail 'It closed by itself'
xdotool type --delay 40 'exit'
xdotool key Return
sleep 2
shot closed
