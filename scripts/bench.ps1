# Compares installed versions on one machine: name=setup, in turns.
param([string[]]$Setups, [int]$Rounds = 2)
$ErrorActionPreference = 'Stop'
Get-Process WWAHost, CloudExperienceHost*, UserOOBEBroker, msedgewebview2 -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
$no = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\wsl.exe'
[void](New-Item -Force $no); Set-ItemProperty $no Debugger "$env:SystemRoot\System32\whoami.exe"
$shell = New-Object -ComObject WScript.Shell
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[void](New-Item -ItemType Directory -Force shots)
$dirs = [ordered]@{}
foreach ($s in $Setups) {
    $name, $file = $s -split '=', 2
    $dirs[$name] = "$env:TEMP\bench-$name"
    $q = Start-Process (Resolve-Path $file).Path '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', "/DIR=`"$($dirs[$name])`"" -PassThru -Wait
    if ($q.ExitCode) { throw "setup $name" }
    Copy-Item $dirs[$name] "$($dirs[$name])-copy" -Recurse # The next setup may remove this one.
    $dirs[$name] += '-copy'
}
[void](New-Item -ItemType Directory -Force C:\bench); Copy-Item "$PSScriptRoot\bench.py" C:\bench\bench.py
function Cpu($p) { $p.Refresh(); $p.TotalProcessorTime.TotalMilliseconds }
foreach ($round in 1..$Rounds) { foreach ($name in $dirs.Keys) {
    $env:BLOODYTERM_NO_UPDATES = '1'
    $env:BLOODYTERM_DATA = "$env:TEMP\bench-data-$name-$round"; [void](New-Item -ItemType Directory -Force $env:BLOODYTERM_DATA)
    $out = "C:\bench\$name-$round.txt"; Remove-Item $out -ErrorAction SilentlyContinue
    $p = Start-Process "$($dirs[$name])\bloodyterm.exe" -PassThru
    Start-Sleep 12
    $p.Refresh(); $w = $p.MainWindowHandle
    foreach ($try in 1..3) {
        $shell.SendKeys('{ESC}'); Start-Sleep 1
        [void]$shell.AppActivate($p.Id); Start-Sleep 1
        $shell.SendKeys("python C:\bench\bench.py $w $out~")
        foreach ($i in 1..20) { if (Test-Path $out) { break }; Start-Sleep 1 }
        if (Test-Path $out) { break }
    }
    if (-not (Test-Path $out)) { "$name did not run the bench"; Stop-Process -Id $p.Id -Force; continue }
    foreach ($i in 1..240) { if ((Test-Path $out) -and (Select-String -Quiet '^end$' $out)) { break }; Start-Sleep 1 }
    Start-Sleep 2; $a = Cpu $p; $busy = [Diagnostics.Stopwatch]::StartNew(); Start-Sleep 6; $blink = (Cpu $p) - $a; $blink /= $busy.ElapsedMilliseconds / 100
    Start-Sleep 7; $a = Cpu $p; $busy.Restart(); Start-Sleep 10; $rest = (Cpu $p) - $a; $rest /= $busy.ElapsedMilliseconds / 100
    "== $name round $round"; if (Test-Path $out) { Get-Content $out }; 'cpu blinking {0:n1}%  after 15 s {1:n1}%  memory {2:n0} MB' -f $blink, $rest, ($p.WorkingSet64 / 1MB)
    $s = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds; $b = New-Object System.Drawing.Bitmap $s.Width, $s.Height
    [System.Drawing.Graphics]::FromImage($b).CopyFromScreen(0, 0, 0, 0, $b.Size); $b.Save("$pwd\shots\$name-$round.png")
    Stop-Process -Id $p.Id -Force; Start-Sleep 2
} }
