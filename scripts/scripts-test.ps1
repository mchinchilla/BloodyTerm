# Scripts in the installed program, against telnet-test-server.py. setup-test.ps1 calls it with the program open.
$said = "$env:TEMP\bt-script.log"
$heard = "$env:TEMP\bt-telnet.log"
$far = "$env:BLOODYTERM_DATA\scripts"
Remove-Item $said, $heard -ErrorAction SilentlyContinue
[void](New-Item -ItemType Directory -Force $far)
Copy-Item "$PSScriptRoot\scripts-test.py" "$far\zz-all.py"
Set-Content "$far\zz-busy.py" "while True: pass"
Set-Content "$far\zz-asleep.py" "import time`ntime.sleep(999)"
$telnetd = Start-Process python "`"$PSScriptRoot\telnet-test-server.py`"", '2323', $heard -PassThru -NoNewWindow
function Wait-Said([string]$file, [string]$like, [int]$seconds = 20) {
    foreach ($i in 1..($seconds * 4)) {
        if (@(Get-Content $file -Encoding utf8 -ErrorAction SilentlyContinue | Where-Object { $_ -match $like }).Count) { return $true }
        Start-Sleep -Milliseconds 250
    }
    $false
}
function Get-Scripts { @(Get-CimInstance Win32_Process | Where-Object { $_.Name -like 'python*' -and $_.CommandLine -match 'crt\.py' }) }
function Invoke-Palette([string]$name) {
    Set-Front
    Send-Chord '^+p'
    Start-Sleep 1
    $shell.SendKeys($name)
    Start-Sleep 1
    Get-Shot "script-palette-$($name -replace '\W', '-')"
    $shell.SendKeys('~')
}
if (-not (Wait-Said $heard '^ready')) { throw 'The telnet server did not start' }
Set-Front
Send-Chord '^+n'
Start-Sleep 2
$shell.SendKeys('telnet 127.0.0.1 2323')
Start-Sleep 1
$shell.SendKeys('~')
if (-not (Wait-Said $heard '^open')) { Get-Shot 'script-failed'; throw 'Telnet did not connect' }
Start-Sleep 2
$clock = [Diagnostics.Stopwatch]::StartNew()
Invoke-Palette 'zz-all'
if (-not (Wait-Said $said '^python')) { Get-Shot 'script-failed'; Get-Scripts | Format-List CommandLine; throw 'The script did not start' }
if (Wait-Said $said '^resize now|^BAD \w+:' 150) {
    Add-Type -Namespace Native -Name Win -MemberDefinition '[DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr w, int x, int y, int width, int height, bool draw); public struct R { public int L, T, Rr, B; } [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr w, out R r);'
    $p.Refresh()
    $was = New-Object Native.Win+R
    [void][Native.Win]::GetWindowRect($p.MainWindowHandle, [ref]$was)
    Start-Sleep 1
    [void][Native.Win]::MoveWindow($p.MainWindowHandle, 0, 0, 800, 520, $true)
    Start-Sleep 3
    [void][Native.Win]::MoveWindow($p.MainWindowHandle, $was.L, $was.T, $was.Rr - $was.L, $was.B - $was.T, $true)
}
if (Wait-Said $said '^box now' 60) { Start-Sleep 2; Get-Shot 'script-box'; Set-Front; $shell.SendKeys('~') }
$done = Wait-Said $said '^end' 20
Start-Sleep 1
Get-Shot 'script-end'
Get-Content $said -Encoding utf8 | ForEach-Object { "Script: $_" }
"Script: all took $([int]$clock.Elapsed.TotalSeconds) s"
$bad = @()
if (-not $done) { $bad += 'the script did not reach the end' }
$bad += @(Get-Content $said -Encoding utf8 | Where-Object { $_ -match '^BAD' })
# Stopping one that does not listen, one that sleeps, and closing the program with one running.
foreach ($name in 'zz-busy', 'zz-asleep') {
    Invoke-Palette $name
    foreach ($i in 1..20) { if (Get-Scripts) { break }; Start-Sleep -Milliseconds 500 }
    if (-not (Get-Scripts)) { $bad += "$name did not start"; Get-Shot "script-$name"; continue }
    Start-Sleep 1
    Invoke-Palette 'Stop the script'
    foreach ($i in 1..16) { if (-not (Get-Scripts)) { break }; Start-Sleep -Milliseconds 500 }
    Get-Shot "script-$name"
    if (Get-Scripts) { $bad += "$name did not stop"; Get-Scripts | ForEach-Object { Stop-Process -Id $_.ProcessId -Force } } else { "Script: $name stops" }
}
# Recording what is typed, and running it.
Invoke-Palette 'Record a script'
Start-Sleep 1
Set-Front
$shell.SendKeys('first~')
Start-Sleep 2
$shell.SendKeys('second~')
Start-Sleep 2
Invoke-Palette 'Record a script'
Start-Sleep 1
Send-Chord '^a' # SendKeys may leave Shift down.
$shell.SendKeys('zz-taped')
Start-Sleep 1
Get-Shot 'script-tape-name'
$shell.SendKeys('~')
Start-Sleep 2
Get-ChildItem $far | ForEach-Object { "Script: there is $($_.Name)" }
$tape = Get-ChildItem $far -Filter '*zz-taped.py' | Select-Object -First 1
if ($tape) {
    Get-Content $tape -Encoding utf8
    $before = @(Get-Content $heard | Where-Object { $_ -eq 'line second' }).Count
    Invoke-Palette 'zz-taped'
    Start-Sleep 6
    Get-Shot 'script-taped'
    if (@(Get-Content $heard | Where-Object { $_ -eq 'line second' }).Count -le $before) { $bad += 'the recorded script did not send the same' } else { 'Script: the recorded one sends the same' }
} else { $bad += 'the recording was not saved' }
Invoke-Palette 'zz-asleep'
foreach ($i in 1..20) { if (Get-Scripts) { break }; Start-Sleep -Milliseconds 500 }
if (-not (Get-Scripts)) { $bad += 'zz-asleep did not start again' }
# Closing the program ends the script that was running.
$p.Refresh()
[void]$p.CloseMainWindow()
if (-not $p.WaitForExit(3000)) {
    Get-Shot 'script-close'
    $shell.SendKeys('~')
    if (-not $p.WaitForExit(8000)) { $bad += 'the program did not close'; Stop-Process -Id $p.Id }
}
Start-Sleep 2
if (Get-Scripts) { $bad += 'closing the program left its script'; Get-Scripts | ForEach-Object { Stop-Process -Id $_.ProcessId -Force } } else { 'Script: closing the program ends it' }
# Again, with a session that has a script on connect, and with Python out of the PATH, as its installer leaves it.
$file = "$env:BLOODYTERM_DATA\hosts.json"
$j = Get-Content $file -Raw -Encoding utf8 | ConvertFrom-Json
$j.hosts = @($j.hosts) + [pscustomobject]@{ id = 990001; name = 'zz-enter'; host = '127.0.0.1'; user = ''; port = 2323; kind = 'telnet'; script = 'zz-enter.py' }
foreach ($h in $j.hosts) { if ($h.name -eq 'zz-good') { $h | Add-Member -Force script 'zz-ssh.py' } }
[IO.File]::WriteAllText($file, ($j | ConvertTo-Json -Depth 8))
$entered = "$env:TEMP\bt-enter.log"
Remove-Item $entered -ErrorAction SilentlyContinue
Set-Content "$far\zz-enter.py" "import os, sys, tempfile`nok = crt.Screen.WaitForString('`$ ', 10)`ncrt.Screen.Send('from the script\r')`nok = ok and crt.Screen.WaitForString('echo: from the script', 10)`nopen(os.path.join(tempfile.gettempdir(), 'bt-enter.log'), 'w').write('entered %s %s' % (bool(ok), sys.executable))"
$path = $env:PATH
$env:PATH = (@($path.Split(';') | Where-Object { $_ -and -not (Test-Path (Join-Path $_ 'python.exe')) }) -join ';')
$p = Start-Process "$dir\bloodyterm.exe" -PassThru
$env:PATH = $path
Start-Sleep 10
Set-Front
Send-Chord '^+n'
Start-Sleep 2
$shell.SendKeys('zz-enter')
Start-Sleep 1
$shell.SendKeys('~')
if (Wait-Said $entered '^entered True' 30) { "Script: on connect, $(Get-Content $entered)" } else { $bad += "the script on connect did not run: $(Get-Content $entered -ErrorAction SilentlyContinue)" }
Get-Shot 'script-on-connect'
# The same over SSH, which starts once the password is accepted.
$overssh = "$env:TEMP\bt-ssh-script.log"
Remove-Item $overssh -ErrorAction SilentlyContinue
Set-Content "$far\zz-ssh.py" "import os, tempfile`nok = crt.Session.Connected`ncrt.Screen.Synchronous = True`ncrt.Screen.IgnoreEscape = True`ncrt.Screen.Send('echo on%OS%e\r')`nok = ok and crt.Screen.WaitForString('onWindows_NTe', 20)`nopen(os.path.join(tempfile.gettempdir(), 'bt-ssh-script.log'), 'w').write('ssh %s' % bool(ok))"
Start-Sleep 3
Set-Front
Send-Chord '^+n'
Start-Sleep 2
$shell.SendKeys('zz-good')
Start-Sleep 1
$shell.SendKeys('~')
if (Wait-Said $overssh '^ssh True' 45) { 'Script: on connect over SSH' } else { $bad += "the script did not run over SSH: $(Get-Content $overssh -ErrorAction SilentlyContinue)" }
Get-Shot 'script-ssh'
Stop-Process -Id $telnetd.Id
if ($bad) { throw "Scripts, failed: $($bad -join '; ')" }
'Scripts: everything checked'
