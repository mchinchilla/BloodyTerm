# Windows PowerShell 5.1 includes a version without inline predictions.
param([string]$To = (Join-Path $PSScriptRoot '..\build\modules\PSReadLine'))
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$version = '2.4.5'
$sha256 = 'CB9390E9733208456C234A7971D1EC4A917886C239502AAB68F4B71AA4BBA235'
$zip = Join-Path $PSScriptRoot "..\build\psreadline-$version.zip"
[void](New-Item -ItemType Directory -Force $To)
if (-not (Test-Path -LiteralPath $zip) -or (Get-FileHash -LiteralPath $zip).Hash -ne $sha256) {
    Invoke-WebRequest "https://cdn.powershellgallery.com/packages/psreadline.$version.nupkg" -OutFile $zip -UseBasicParsing
    if ((Get-FileHash -LiteralPath $zip).Hash -ne $sha256) { throw "Unexpected PSReadLine checksum" }
}
Add-Type -AssemblyName System.IO.Compression.FileSystem
$z = [IO.Compression.ZipFile]::OpenRead($zip)
try {
    foreach ($e in $z.Entries) {
        if ($e.FullName -notmatch '^(netstd/|net6plus/)?[\w.]+(\.dll|\.psd1|\.psm1|\.ps1xml)$|^License\.txt$') { continue }
        $path = Join-Path $To "$version\$($e.FullName)"
        [void](New-Item -ItemType Directory -Force (Split-Path $path))
        [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $path, $true)
    }
}
finally { $z.Dispose() }
