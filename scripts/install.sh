#!/bin/sh
# Installs BloodyTerm for the current user on macOS or Linux.
#   ./install.sh               from a release, or scripts/install.sh from a checkout, which compiles it first
#   ./install.sh --uninstall   removes the app; your session and settings stay
set -eu
here=$(cd "$(dirname "$0")" && pwd)

os=$(uname -s)
home=$HOME/.local
data=${XDG_DATA_HOME:-$home/share}
entry=$data/applications/bloodyterm.desktop
icon=$data/icons/hicolor/256x256/apps/bloodyterm.png
app=$HOME/Applications/BloodyTerm.app

if [ "${1:-}" = "--uninstall" ]; then
    if [ "$os" = Darwin ]; then
        rm -rf "$app"
    else
        rm -f "$entry" "$icon" "$home/lib/bloodyterm/libwgpu_native.so"
        rmdir "$home/lib/bloodyterm" 2>/dev/null || true
        rm -rf "$home/share/bloodyterm/fonts"
    fi
    rm -f "$home/bin/bloodyterm"
    echo "BloodyTerm was removed."
    exit 0
fi

# In a release the program sits next to this script.
if [ -x "$here/bin/bloodyterm" ]; then
    root=$here; bin=$here/bin/bloodyterm; fonts=$here/share/bloodyterm/fonts; png=$here/share/bloodyterm/bloodyterm.png
else
    root=$(cd "$here/.." && pwd); bin=$root/build/bloodyterm; fonts=$root/assets/fonts; png=$root/brand/bloodyterm-icon-256.png
    cd "$root"
    mkdir -p build
    blood pkg fetch
    blood build bloodyterm.main -o build/bloodyterm
fi
mkdir -p "$home/bin"

case "$os" in
Darwin)
    mkdir -p "$HOME/Applications"
    rm -rf "$app"
    sh "$root/scripts/app.sh" "$bin" "$app"
    ln -sf "$app/Contents/MacOS/bloodyterm" "$home/bin/bloodyterm"
    echo "BloodyTerm is installed in $app" ;;
Linux)
    # Replacing the file instead of writing over it works while BloodyTerm is open.
    cp "$bin" "$home/bin/bloodyterm.new"
    chmod 755 "$home/bin/bloodyterm.new"
    mv -f "$home/bin/bloodyterm.new" "$home/bin/bloodyterm"
    if [ -f "$here/lib/bloodyterm/libwgpu_native.so" ]; then
        mkdir -p "$home/lib/bloodyterm"
        cp "$here/lib/bloodyterm/libwgpu_native.so" "$home/lib/bloodyterm/libwgpu_native.so.new"
        mv -f "$home/lib/bloodyterm/libwgpu_native.so.new" "$home/lib/bloodyterm/libwgpu_native.so"
    fi
    mkdir -p "$home/share/bloodyterm/fonts" "$(dirname "$entry")" "$(dirname "$icon")"
    cp "$fonts"/* "$home/share/bloodyterm/fonts/"
    cp "$png" "$icon"
    cat > "$entry" <<D
[Desktop Entry]
Type=Application
Name=BloodyTerm
Comment=Terminal
Exec="$home/bin/bloodyterm" %F
Icon=bloodyterm
Terminal=false
Categories=System;TerminalEmulator;
MimeType=inode/directory;
D
    echo "BloodyTerm is installed in $home/bin/bloodyterm" ;;
*) echo "Unsupported system: $os" >&2; exit 1 ;;
esac
