# Downloads Microsoft's console host (MIT), several times faster than the one in Windows, into build\conpty-<arch>.
param([ValidateSet('x64', 'arm64')][string]$Arch = 'x64', [string]$To = (Join-Path $PSScriptRoot "..\build\conpty-$Arch"))
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$version = '1.25.261218001'
$sha256 = '86e2d70f26646b6d717471d31d3c66651de9c2d96fd3e893a798e1682c9054ed'

[void](New-Item -ItemType Directory -Force $To)
$To = (Resolve-Path -LiteralPath $To).Path
$zip = Join-Path (Split-Path $To) "conpty-$version.zip"
if (-not (Test-Path -LiteralPath $zip) -or (Get-FileHash -LiteralPath $zip).Hash -ne $sha256) {
    Invoke-WebRequest "https://api.nuget.org/v3-flatcontainer/microsoft.windows.console.conpty/$version/microsoft.windows.console.conpty.$version.nupkg" -OutFile $zip -UseBasicParsing
    if ((Get-FileHash -LiteralPath $zip).Hash -ne $sha256) { throw "$zip is not the expected file" }
}
Add-Type -AssemblyName System.IO.Compression.FileSystem
$z = [IO.Compression.ZipFile]::OpenRead($zip)
try {
    foreach ($f in "runtimes/win-$Arch/native/conpty.dll", "build/native/runtimes/$Arch/OpenConsole.exe") {
        $e = $z.GetEntry($f)
        if (-not $e) { throw "$f is not in the package" }
        [IO.Compression.ZipFileExtensions]::ExtractToFile($e, (Join-Path $To $e.Name), $true)
    }
}
finally { $z.Dispose() }
"The console host is in $To"
