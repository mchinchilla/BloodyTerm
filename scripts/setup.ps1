# Puts the program and what goes beside it together, and makes the installer with Inno Setup 6.
#   scripts\setup.ps1 -Arch x64 -Program build\bloodyterm-x64.exe
param([ValidateSet('x64', 'arm64')][string]$Arch = 'x64', [Parameter(Mandatory)][string]$Program)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$out = "$root\build\windows-$Arch"
$version = [regex]::Match((Get-Content -Raw "$root\package.blood"), '(?m)^\s*version: "(.*)"').Groups[1].Value
[void](New-Item -ItemType Directory -Force $out, "$out\assets")
Copy-Item $Program "$out\bloodyterm.exe"
& "$PSScriptRoot\conpty.ps1" -Arch $Arch
& "$PSScriptRoot\psreadline.ps1"
Copy-Item "$root\build\conpty-$Arch\conpty.dll", "$root\build\conpty-$Arch\OpenConsole.exe", "$root\native\conpty-LICENSE.txt", "$root\build\curl-$Arch\curl-LICENSE.txt", "$root\LICENSE" $out
Copy-Item -Recurse -Force "$root\assets\fonts", "$root\build\modules" "$out\assets"
$iscc = @("${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe", "$env:ProgramFiles\Inno Setup 6\ISCC.exe", "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $iscc) { throw 'Inno Setup 6 is missing: https://jrsoftware.org/isdl.php' }
& $iscc /Qp "/DArch=$Arch" "/DVersion=$version" "$PSScriptRoot\setup.iss"
if ($LASTEXITCODE) { throw "Inno Setup ended with $LASTEXITCODE" }
"$root\build\release\BloodyTerm-$version-windows-$Arch-setup.exe"
