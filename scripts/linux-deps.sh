#!/bin/sh
# Gets what BloodyTerm needs to be built on Ubuntu 24.04 or Debian 13: packages, and wgpu-native, which no distribution brings.
#   sh scripts/linux-deps.sh
# Blood only takes headers from the system's folders, so the library goes to /usr/local. Then build with BLOOD_CC=clang-19.
set -eu
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
version=v29.0.0.0
case "$(uname -m)" in
x86_64) kind=x86_64; sum=cf614af80f23c6364a13f6569e7ae4ca7367ebf6062e3d3d6e80e205264636b4 ;;
aarch64) kind=aarch64; sum=d763c855a15ab77d43638769514e4cb24b2ab025928160ffbd8b791b1d5a083f ;;
*) echo "There is no wgpu-native for $(uname -m)" >&2; exit 1 ;;
esac
root=; [ "$(id -u)" = 0 ] || root=sudo
$root apt-get update -q
$root env DEBIAN_FRONTEND=noninteractive apt-get install -yq --no-install-recommends ca-certificates clang-19 lld-19 curl unzip xz-utils zstd git openssh-client openssh-sftp-server python3 \
    libcurl4-openssl-dev libwayland-dev libxkbcommon-dev libxcb1-dev libxcb-randr0-dev libxcb-xkb-dev libxkbcommon-x11-dev \
    libx11-dev libx11-xcb-dev libfreetype-dev libharfbuzz-dev libfontconfig-dev libdbus-1-dev
curl -sfL -o "$dir/wgpu.zip" "https://github.com/gfx-rs/wgpu-native/releases/download/$version/wgpu-linux-$kind-release.zip"
echo "$sum  $dir/wgpu.zip" | sha256sum -c -
unzip -qo "$dir/wgpu.zip" -d "$dir/wgpu"
$root mkdir -p /usr/local/include/webgpu /usr/local/lib
$root cp "$dir"/wgpu/include/webgpu/*.h /usr/local/include/webgpu/
$root cp "$dir/wgpu/lib/libwgpu_native.so" /usr/local/lib/
$root ldconfig
