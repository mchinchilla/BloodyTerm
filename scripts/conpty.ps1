# Downloads Microsoft's console host (MIT), several times faster than the one in Windows, into build\conpty.
param([string]$To = (Join-Path $PSScriptRoot '..\build\conpty'))
$ErrorActionPreference = 'Stop'
$version = '1.25.261218001'
$sha256 = '86e2d70f26646b6d717471d31d3c66651de9c2d96fd3e893a798e1682c9054ed'

[void](New-Item -ItemType Directory -Force $To)
$To = (Resolve-Path -LiteralPath $To).Path
$zip = Join-Path $To "conpty-$version.zip"
if (-not (Test-Path -LiteralPath $zip) -or (Get-FileHash -LiteralPath $zip).Hash -ne $sha256) {
    $ProgressPreference = 'SilentlyContinue'
    Invoke-WebRequest "https://api.nuget.org/v3-flatcontainer/microsoft.windows.console.conpty/$version/microsoft.windows.console.conpty.$version.nupkg" -OutFile $zip -UseBasicParsing
    if ((Get-FileHash -LiteralPath $zip).Hash -ne $sha256) { throw "$zip is not the expected file" }
}
Add-Type -AssemblyName System.IO.Compression.FileSystem
$z = [IO.Compression.ZipFile]::OpenRead($zip)
try {
    foreach ($f in 'runtimes/win-x64/native/conpty.dll', 'build/native/runtimes/x64/OpenConsole.exe') {
        $e = $z.GetEntry($f)
        [IO.Compression.ZipFileExtensions]::ExtractToFile($e, (Join-Path $To $e.Name), $true)
    }
}
finally { $z.Dispose() }

# The ConPTY package does not include the COM marshaler for incoming consoles.
$release = '1.25.3551.0'
$archive = Join-Path $To "terminal-$release.zip"
$expected = '46ec9ce3b2a5ab413bd16136302b8213fd56a2ea7d5f94a9f6a3866ff31ede52'
if (!(Test-Path -LiteralPath $archive) -or (Get-FileHash -LiteralPath $archive).Hash -ne $expected) {
    $ProgressPreference = 'SilentlyContinue'
    Invoke-WebRequest "https://github.com/microsoft/terminal/releases/download/v$release/Microsoft.WindowsTerminal_$($release)_x64.zip" -OutFile $archive -UseBasicParsing
    if ((Get-FileHash -LiteralPath $archive).Hash -ne $expected) { throw 'Unexpected terminal archive' }
}
$z = [IO.Compression.ZipFile]::OpenRead($archive)
try {
    $e = $z.GetEntry("terminal-$release/OpenConsoleProxy.dll")
    [IO.Compression.ZipFileExtensions]::ExtractToFile($e, (Join-Path $To $e.Name), $true)
}
finally { $z.Dispose() }
"The console host is in $To"
