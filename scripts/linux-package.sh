#!/bin/sh
# Builds BloodyTerm and makes the .deb and the AppImage, which it leaves in build/release.
#   sh scripts/linux-package.sh
# It runs on systems as new as the one that builds it: for a release, Ubuntu 22.04. Needs scripts/linux-deps.sh, patchelf,
# squashfs-tools and binutils.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
version=$(sed -n 's/^ *version: "\(.*\)"/\1/p' "$root/package.blood" | head -1)
runtime=20251108
case "$(uname -m)" in
x86_64) arch=x64; deb=amd64; kind=x86_64; sum=2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d ;;
aarch64) arch=arm64; deb=arm64; kind=aarch64; sum=00cbdfcf917cc6c0ff6d3347d59e0ca1f7f45a6df1a428a0d6d8a78664d87444 ;;
*) echo "There are no packages for $(uname -m)" >&2; exit 1 ;;
esac
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
chmod 755 "$dir"
umask 022
out=$root/build/release
name=$out/BloodyTerm-$version-linux-$arch
mkdir -p "$out"

# Debian and Ubuntu put versions in libcurl that others do not have, and there the program would complain at every start. It is
# linked against a library with the same names and nothing inside, without versions, which is only there while it is built.
stub=/usr/local/lib/libcurl.so
[ ! -e "$stub" ] || { echo "$stub already exists" >&2; exit 1; }
sudo=; [ "$(id -u)" = 0 ] || sudo=sudo
grep -oh 'curl_[a-z_]*(' "$root/native/ftp_curl.c" | sort -u | sed 's/(.*/(void) {}/; s/^/void /' > "$dir/stub.c"
"${BLOOD_CC:-cc}" -shared -fPIC -fno-builtin -Wl,-soname,libcurl.so.4 -o "$dir/stub.so" "$dir/stub.c"
trap '$sudo rm -f "$stub"; rm -rf "$dir"' EXIT
$sudo cp "$dir/stub.so" "$stub"
cd "$root"
blood pkg fetch
blood build bloodyterm.main -o build/bloodyterm
$sudo rm -f "$stub"
if objdump -T build/bloodyterm | grep -q CURL_; then echo "libcurl was linked with versions" >&2; exit 1; fi

# What both have inside. The program looks for its library and its fonts from where it is.
p=$dir/deb
mkdir -p "$p/usr/bin" "$p/usr/lib/bloodyterm" "$p/usr/share/bloodyterm/fonts" "$p/usr/share/applications" "$p/usr/share/icons/hicolor/256x256/apps" "$p/usr/share/doc/bloodyterm" "$p/DEBIAN"
install -m 755 "$root/build/bloodyterm" "$p/usr/bin/bloodyterm"
patchelf --set-rpath '$ORIGIN/../lib/bloodyterm' "$p/usr/bin/bloodyterm"
install -m 644 /usr/local/lib/libwgpu_native.so "$p/usr/lib/bloodyterm/"
install -m 644 "$root"/assets/fonts/* "$p/usr/share/bloodyterm/fonts/"
install -m 644 "$root/brand/bloodyterm-icon-256.png" "$p/usr/share/icons/hicolor/256x256/apps/bloodyterm.png"
{ cat "$root/LICENSE"; printf '\nIt includes wgpu-native (https://github.com/gfx-rs/wgpu-native), MIT or Apache-2.0. The licenses of the fonts are in /usr/share/bloodyterm/fonts.\n'; } > "$p/usr/share/doc/bloodyterm/copyright"
cat > "$p/usr/share/applications/bloodyterm.desktop" <<D
[Desktop Entry]
Type=Application
Name=BloodyTerm
Comment=Terminal with SSH sessions and file transfer
Comment[es]=Terminal con sesiones SSH y copia de archivos
Exec=bloodyterm %F
Icon=bloodyterm
Terminal=false
Categories=System;TerminalEmulator;
Keywords=shell;ssh;sftp;ftp;telnet;serial;
MimeType=inode/directory;
StartupWMClass=Bloodyterm
D

# The oldest C library that has all it asks for.
libc=$(objdump -T "$p/usr/bin/bloodyterm" "$p/usr/lib/bloodyterm/libwgpu_native.so" | grep -o 'GLIBC_2[0-9.]*' | sed 's/GLIBC_//' | sort -Vu | tail -1)
# Every library it loads must be in this list; the ones it opens by itself (Vulkan) no tool sees.
depends="libc6 (>= $libc)"
for lib in $(readelf -d "$p/usr/bin/bloodyterm" "$p/usr/lib/bloodyterm/libwgpu_native.so" | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p' | sort -u); do
    case "$lib" in
    libc.so.6|libm.so.6|libdl.so.2|libpthread.so.0|librt.so.1|ld-linux*|libwgpu_native.so) ;;
    libgcc_s.so.1) depends="$depends, libgcc-s1" ;;
    libcurl.so.4) depends="$depends, libcurl4t64 | libcurl4" ;;
    libxcb.so.1) depends="$depends, libxcb1" ;;
    libxcb-randr.so.0) depends="$depends, libxcb-randr0" ;;
    libfontconfig.so.1) depends="$depends, libfontconfig1" ;;
    libfreetype.so.6) depends="$depends, libfreetype6" ;;
    libharfbuzz.so.0) depends="$depends, libharfbuzz0b" ;;
    libwayland-client.so.0) depends="$depends, libwayland-client0" ;;
    libxkbcommon.so.0) depends="$depends, libxkbcommon0" ;;
    *) echo "No package is known for $lib" >&2; exit 1 ;;
    esac
done
cat > "$p/DEBIAN/control" <<D
Package: bloodyterm
Version: $version
Architecture: $deb
Maintainer: BloodyTerm <https://github.com/mchinchilla/BloodyTerm/issues>
Installed-Size: $(du -sk "$p/usr" | cut -f1)
Depends: $depends, libvulkan1, openssh-client
Recommends: mesa-vulkan-drivers, libsecret-tools, python3, xdg-utils, zenity | kdialog, libglib2.0-bin
Section: net
Priority: optional
Homepage: https://github.com/mchinchilla/BloodyTerm
Description: terminal with SSH sessions and file transfer
 Saved SSH, Telnet, serial and FTP sessions, file transfer with two panes,
 scripts compatible with those of SecureCRT and session logs.
D
dpkg-deb --root-owner-group -Zxz --build "$p" "$name.deb"

# The AppImage: its runtime, and after it the same files.
curl -sfL -o "$dir/runtime" "https://github.com/AppImage/type2-runtime/releases/download/$runtime/runtime-$kind"
echo "$sum  $dir/runtime" | sha256sum -c -
rm -r "$p/DEBIAN"
cat > "$p/AppRun" <<'D'
#!/bin/sh
# What the AppImage leaves set would reach every program of the terminal; zsh even takes ARGV0 as the name of each one.
here=$(dirname "$(readlink -f "$0")")
# The program reads this one, to know which file to update, and removes it.
export BLOODYTERM_IMAGE="${APPIMAGE:-}"
unset ARGV0 APPIMAGE APPDIR OWD APPIMAGE_EXTRACT_AND_RUN
exec "$here/usr/bin/bloodyterm" "$@"
D
chmod 755 "$p/AppRun"
cp "$p/usr/share/applications/bloodyterm.desktop" "$p/usr/share/icons/hicolor/256x256/apps/bloodyterm.png" "$p/"
ln -s bloodyterm.png "$p/.DirIcon"
mksquashfs "$p" "$dir/image" -root-owned -noappend -comp zstd -quiet -no-progress
cat "$dir/runtime" "$dir/image" > "$name.AppImage"
chmod 755 "$name.AppImage"
echo "glibc $libc; $depends"
ls -l "$name.deb" "$name.AppImage"
