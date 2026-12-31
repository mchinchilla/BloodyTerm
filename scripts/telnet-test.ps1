# Telnet in the installed program, against telnet-test-server.py. setup-test.ps1 calls it with the program open.
# With -Serial 'COM20,COM21', two ports joined to each other, it also tries the serial port.
param([string]$Serial = '')
Add-Type -Namespace Native -Name Win -MemberDefinition '[DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr w, int x, int y, int width, int height, bool draw); public struct R { public int L, T, Rr, B; } [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr w, out R r);'
$near, $other = $Serial.Split(',')
$heard = "$env:TEMP\bt-telnet.log"
Remove-Item $heard -ErrorAction SilentlyContinue
$list = @("$PSScriptRoot\telnet-test-server.py", '2323', $heard); if ($other) { $list += $other }
$telnetd = Start-Process python $list -PassThru -NoNewWindow
# Waits until the server has written at least that many lines like that one.
function Wait-Heard([string]$like, [int]$times = 1, [int]$seconds = 20) {
    foreach ($i in 1..($seconds * 4)) {
        if (@(Get-Content $heard -Encoding utf8 -ErrorAction SilentlyContinue | Where-Object { $_ -match $like }).Count -ge $times) { return $true }
        Start-Sleep -Milliseconds 250
    }
    $false
}
function Assert-Heard([string]$like, [string]$what, [int]$times = 1) {
    if (Wait-Heard $like $times) { "Telnet and serial: $what"; return }
    Get-Shot 'line-failed'
    Get-Content $heard -Encoding utf8 | Select-Object -Last 20
    Get-CimInstance Win32_Process | Where-Object CommandLine -Match 'bloodyterm|BLOODYTERM' | Format-Table ProcessId, ParentProcessId, CommandLine | Out-String -Width 220
    throw "Telnet and serial, failed: $what"
}
function Open-Typed([string]$target) {
    Set-Front
    Send-Chord '^+n'
    Start-Sleep 2
    $shell.SendKeys($target)
    Start-Sleep 1
    $shell.SendKeys('~')
}
# These machines sometimes lose the first letter: a second try is only for what was typed.
function Send-Line([string]$text) {
    foreach ($try in 1..2) {
        Set-Front
        $shell.SendKeys("$text~")
        if (Wait-Heard "^line $text$" 1 6) { return }
    }
    Assert-Heard "^line $text$" "typing $text"
}
function Send-Break {
    Set-Front
    Send-Chord '^+p'
    Start-Sleep 1
    $shell.SendKeys('Send a Break')
    Start-Sleep 1
    $shell.SendKeys('~')
}
if (-not (Wait-Heard '^ready')) { throw 'The telnet server did not start' }
Open-Typed 'telnet 127.0.0.1 2323'
Assert-Heard '^open' 'telnet connects'
Assert-Heard '^size \d+x\d+' 'telnet says the size of the pane'
Send-Line 'hello'
'Telnet and serial: what is typed arrives'
Set-Clipboard "ma$([char]0xF1)ana $([char]0x20AC) $([char]::ConvertFromUtf32(0x1F600))"
Set-Front
Send-Chord '^+v'
Start-Sleep 1
$shell.SendKeys('~')
Assert-Heard "^line ma$([char]0xF1)ana $([char]0x20AC) $([char]::ConvertFromUtf32(0x1F600))$" 'letters with accents and symbols arrive'
Get-Shot 'line-telnet'
$shell.SendKeys('^c')
Assert-Heard '^interrupt' 'Ctrl+C arrives'
Send-Break
Assert-Heard '^break' 'telnet Break arrives'
$p.Refresh()
$was = New-Object Native.Win+R
[void][Native.Win]::GetWindowRect($p.MainWindowHandle, [ref]$was)
$sizes = @(Get-Content $heard | Where-Object { $_ -match '^size' }).Count
[void][Native.Win]::MoveWindow($p.MainWindowHandle, 0, 0, 760, 500, $true)
Assert-Heard '^size' 'the new size arrives' ($sizes + 1)
[void][Native.Win]::MoveWindow($p.MainWindowHandle, $was.L, $was.T, $was.Rr - $was.L, $was.B - $was.T, $true)
Start-Sleep 1
Send-Line 'big'
Start-Sleep 4
Get-Shot 'line-big'
Send-Line 'after'
'Telnet and serial: a lot of text does not stop it'
Send-Line 'cut'
Assert-Heard '^open' 'telnet connects again by itself after a cut' 2
Start-Sleep 2
Get-Shot 'line-again'
Send-Line 'bye'
Start-Sleep 8
Get-Shot 'line-bye'
if (Wait-Heard '^open' 3 1) { throw 'Telnet connected again after the server closed' }
'Telnet and serial: a closed session stays closed'
# Closing a pane that is connected, with the program open, ends its connection and its process.
function Get-Bridges { @(Get-Process bloodyterm -ErrorAction SilentlyContinue | Where-Object Id -NE $p.Id).Count }
function Close-Pane([string]$what) {
    if ((Get-Bridges) -lt 1) { throw "There is no process for $what" }
    Set-Front
    Send-Chord '^+w'
    Start-Sleep 2
    Get-Shot "line-close-$what"
    # It asks first, because the session is connected.
    if ((Get-Bridges) -lt 1) { throw "The pane of $what closed without asking" }
    $shell.SendKeys('~')
    foreach ($i in 1..20) { if (-not (Get-Bridges)) { break }; Start-Sleep -Milliseconds 500 }
    if (Get-Bridges) { throw "Closing the pane of $what left its process" }
    "Telnet and serial: closing the pane of $what ends it"
}
$closed = @(Get-Content $heard | Where-Object { $_ -eq 'closed' }).Count
Open-Typed 'telnet 127.0.0.1 2323'
Assert-Heard '^open' 'telnet connects in another tab' 3
Start-Sleep 1
Close-Pane 'telnet'
Assert-Heard '^closed' 'the server notices' ($closed + 1)
Open-Typed 'telnet 127.0.0.1 2399'
Start-Sleep 6
Get-Shot 'line-refused'
Open-Typed 'COM77 9600'
Start-Sleep 4
Get-Shot 'line-no-port'
if ($near) {
    if (-not (Wait-Heard '^serial ready')) { throw 'The other end of the serial port did not open' }
    Open-Typed "$near 115200"
    Start-Sleep 4
    Send-Line 'serie'
    Get-Shot 'line-serial'
    'Telnet and serial: what is typed arrives at the serial port'
    Send-Break
    Assert-Heard '^serial break' 'serial Break arrives'
    Open-Typed "$near 115200"
    Start-Sleep 4
    Get-Shot 'line-busy'
    # The one that did not open first, and then the one that is using the port.
    Set-Front
    Send-Chord '^+w'
    Start-Sleep 2
    Close-Pane 'serial'
    Open-Typed "$near 115200"
    Start-Sleep 4
    Send-Line 'otra'
    'Telnet and serial: the port opens again after closing its pane'
    Get-Shot 'line-serial-again'
}
# The form of a new session shows the kinds.
Set-Front
Send-Chord '^+p'
Start-Sleep 1
$shell.SendKeys('New session')
Start-Sleep 1
$shell.SendKeys('~')
Start-Sleep 1
Invoke-Named 'FTP'
Start-Sleep 1
Get-Shot 'line-form'
$shell.SendKeys('{ESC}')
Stop-Process -Id $telnetd.Id
