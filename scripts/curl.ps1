# Builds libcurl (curl license), only with FTP and HTTP and with Windows' own encryption, and leaves it where the compiler looks.
# Run it in a Visual Studio prompt for the same kind of computer the program is for; it needs Clang, CMake and Ninja.
#   scripts\curl.ps1 -Arch x64
param([ValidateSet('x64', 'arm64')][string]$Arch = 'x64')
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$version = '8.24.0'
$sha256 = '1642995619fee78e8a7eac5e5d1ef518222b176dc801225ffeb10e2b58fcb413'
$build = Join-Path (Split-Path $PSScriptRoot) 'build'
[void](New-Item -ItemType Directory -Force $build)
$zip = "$build\curl-$version.zip"
$to = "$build\curl-$Arch"
if (-not (Test-Path -LiteralPath $zip) -or (Get-FileHash -LiteralPath $zip).Hash -ne $sha256) {
    Invoke-WebRequest "https://github.com/curl/curl/releases/download/curl-$($version.Replace('.', '_'))/curl-$version.zip" -OutFile $zip -UseBasicParsing
    if ((Get-FileHash -LiteralPath $zip).Hash -ne $sha256) { throw "$zip is not the expected file" }
}
Expand-Archive -LiteralPath $zip -DestinationPath $build -Force
$off = 'LDAP', 'LDAPS', 'FILE', 'TFTP', 'TELNET', 'DICT', 'GOPHER', 'IMAP', 'POP3', 'SMTP', 'SMB', 'RTSP', 'MQTT', 'WEBSOCKETS', 'IPFS' | ForEach-Object { "-DCURL_DISABLE_$_=ON" }
$kind = if ($Arch -eq 'arm64') { 'aarch64' } else { 'x86_64' }
cmake -S "$build\curl-$version" -B "$to\work" -G Ninja -DCMAKE_BUILD_TYPE=Release "-DCMAKE_INSTALL_PREFIX=$to" `
    -DCMAKE_C_COMPILER=clang "-DCMAKE_C_COMPILER_TARGET=$kind-pc-windows-msvc" -DCMAKE_SYSTEM_NAME=Windows "-DCMAKE_SYSTEM_PROCESSOR=$kind" `
    -DBUILD_SHARED_LIBS=OFF -DBUILD_STATIC_LIBS=ON -DBUILD_CURL_EXE=OFF -DBUILD_TESTING=OFF -DBUILD_EXAMPLES=OFF -DBUILD_LIBCURL_DOCS=OFF -DBUILD_MISC_DOCS=OFF -DENABLE_CURL_MANUAL=OFF `
    -DCURL_STATIC_CRT=ON -DCURL_USE_SCHANNEL=ON -DCURL_USE_LIBPSL=OFF -DCURL_USE_LIBSSH2=OFF -DCURL_ZLIB=OFF -DCURL_BROTLI=OFF -DCURL_ZSTD=OFF -DUSE_NGHTTP2=OFF -DUSE_LIBIDN2=OFF @off
if ($LASTEXITCODE) { throw "CMake ended with $LASTEXITCODE" }
cmake --build "$to\work" --target install
if ($LASTEXITCODE) { throw "Building curl ended with $LASTEXITCODE" }
Copy-Item "$build\curl-$version\COPYING" "$to\curl-LICENSE.txt"
$env:INCLUDE = "$to\include;$env:INCLUDE"
$env:LIB = "$to\lib;$env:LIB"
if ($env:GITHUB_ENV) { "INCLUDE=$env:INCLUDE", "LIB=$env:LIB" >> $env:GITHUB_ENV }
"libcurl is in $to"
