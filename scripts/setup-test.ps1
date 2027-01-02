# Installs a setup, opens the program, checks that a shell runs inside, and uninstalls it. For a throwaway machine.
param([Parameter(Mandatory)][string]$Setup, [string]$Shots = 'shots', [string]$Serial = '')
$ErrorActionPreference = 'Stop'
[void](New-Item -ItemType Directory -Force $Shots)
$Shots = (Resolve-Path $Shots).Path
$dir = "$env:LOCALAPPDATA\Programs\BloodyTerm"
# On x64 it goes in a folder like the one of a user called José, with every symbol that can break a path. On ARM64, in the usual one.
$where = @()
if ($env:PROCESSOR_ARCHITECTURE -eq 'AMD64') { $dir = "$env:LOCALAPPDATA\Jos$([char]0xE9) & P$([char]0xE9)rez (x86) 100%"; $where = @("/DIR=`"$dir`"") }
function Get-Shot([string]$name) {
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    $s = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    $b = New-Object System.Drawing.Bitmap $s.Width, $s.Height
    [System.Drawing.Graphics]::FromImage($b).CopyFromScreen(0, 0, 0, 0, $b.Size)
    $b.Save("$Shots\$name.png")
}
$p = Start-Process $Setup (@('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', "/LOG=$Shots\install.log") + $where) -PassThru -Wait
if ($p.ExitCode) { throw "The setup ended with $($p.ExitCode)" }
foreach ($f in 'bloodyterm.exe', 'conpty.dll', 'OpenConsole.exe', 'assets\fonts\VeinSans-Regular.ttf', 'assets\modules\PSReadLine') {
    if (-not (Test-Path "$dir\$f")) { throw "$f was not installed" }
}
if (-not (Test-Path "$([Environment]::GetFolderPath('Programs'))\BloodyTerm.lnk")) { throw 'There is no Start menu entry' }
# A fresh ARM64 runner covers the desktop with Windows' own first-run questions, which also take the keyboard.
Get-Process WWAHost, CloudExperienceHost*, UserOOBEBroker, msedgewebview2 -ErrorAction SilentlyContinue | ForEach-Object { "Closing $($_.Name)"; Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue }
# The ARM64 machine keeps opening a window of its own to update WSL, which takes the keys. There, wsl becomes a program that ends at once.
if ($env:GITHUB_ACTIONS) {
    Get-CimInstance Win32_Process -Filter "Name = 'wsl.exe'" | ForEach-Object { $up = $_.ParentProcessId; "wsl was opened by $((Get-Process -Id $up -ErrorAction SilentlyContinue).Name) ($up): $($_.CommandLine)" }
    $no = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\wsl.exe'
    [void](New-Item -Force $no)
    Set-ItemProperty $no Debugger "$env:SystemRoot\System32\whoami.exe"
}
# A real SSH server to connect to: Windows' own, on this machine only, entering with a key made here.
$ssh = "$HOME\.ssh"
[void](New-Item -ItemType Directory -Force $ssh)
Get-Command ssh -All | Format-Table Source, Version | Out-String
if (-not (Get-Service sshd -ErrorAction SilentlyContinue)) { Add-WindowsCapability -Online -Name OpenSSH.Server~~~~0.0.1.0 | Out-String }
cmd /c "ssh-keygen -q -t ed25519 -N `"`" -f `"$ssh\bt-user`""
$data = "$env:ProgramData\ssh"
[void](New-Item -ItemType Directory -Force $data)
Start-Service sshd # The first start writes its settings and keys.
Stop-Service sshd
Set-Content "$data\sshd_config" 'Port 22022', 'ListenAddress 127.0.0.1', 'PasswordAuthentication no', 'AuthorizedKeysFile __PROGRAMDATA__/ssh/administrators_authorized_keys', 'Subsystem sftp sftp-server.exe', 'Match User bt-saved', '  PasswordAuthentication yes'
Copy-Item "$ssh\bt-user.pub" "$data\administrators_authorized_keys"
icacls "$data\administrators_authorized_keys" /inheritance:r /grant '*S-1-5-32-544:F' /grant '*S-1-5-18:F' | Out-Null
Start-Service sshd
Add-Content "$ssh\config" 'Host bt-trial', '  HostName 127.0.0.1', '  Port 22022', "  User $env:USERNAME", "  IdentityFile $("$ssh\bt-user".Replace('\', '/'))", '  StrictHostKeyChecking accept-new', 'Host bt-code', '  HostName 127.0.0.1', '  Port 22022', "  User $env:USERNAME", "  IdentityFile $("$ssh\bt-user".Replace('\', '/'))", '  RequestTTY no', '  RemoteCommand cmd'
$said = cmd /c 'ssh -o BatchMode=yes bt-trial echo hello 2>&1' | Out-String
"Plain ssh says: $said"
if ($said -notmatch 'hello') { throw 'The SSH server of the trial does not work' }
# Spaces, accents and & as a user's folder may have: the path goes through cmd.
$env:BLOODYTERM_DATA = Join-Path ([IO.Path]::GetTempPath()) "bt & da$([char]0xF1)a data"
$env:BLOODYTERM_NO_UPDATES = '1'
# An account that enters with a password, made here and never shown. One session has it saved and the other has a wrong one.
$pass = 'Bt9' + [Guid]::NewGuid().ToString('N')
[void](New-LocalUser bt-saved -Password (ConvertTo-SecureString $pass -AsPlainText -Force))
Add-LocalGroupMember -SID 'S-1-5-32-545' -Member bt-saved -ErrorAction SilentlyContinue
. "$PSScriptRoot\test-vault.ps1"
if (-not [Native.Vault]::Put('BloodyTerm:bt-saved@127.0.0.1:22022', $pass)) { throw 'Could not save the password of the trial' }
if (-not [Native.Vault]::Put('BloodyTerm:bt-saved@localhost:22022', 'wrong')) { throw 'Could not save the password of the trial' }
# An FTP server that only accepts encrypted connections, with a certificate that nobody signs.
$ftp = Join-Path ([IO.Path]::GetTempPath()) 'bt-ftp'
[void](New-Item -ItemType Directory -Force $ftp)
if (-not [Native.Vault]::Put('BloodyTerm:ftps://bt@127.0.0.1:2122', $pass)) { throw 'Could not save the password of the trial' }
python -m pip install --quiet pyftpdlib==2.2.0 pyOpenSSL
if ($LASTEXITCODE) { throw 'Could not install the FTP server' }
$pem = Join-Path ([IO.Path]::GetTempPath()) 'bt-ftp.pem'
& "$env:ProgramFiles\Git\usr\bin\openssl.exe" req -x509 -newkey rsa:2048 -nodes -keyout "$pem.key" -out "$pem.crt" -days 2 -subj '/CN=bt-trial' 2>$null
Get-Content "$pem.key", "$pem.crt" | Set-Content $pem
$ftpd = Start-Process python "`"$PSScriptRoot\ftp-test-server.py`"", '2122', 'bt', $pass, "`"$ftp`"", "`"$pem`"" -PassThru -WindowStyle Hidden -RedirectStandardError "$pem.log"
[void](New-Item -ItemType Directory -Force $env:BLOODYTERM_DATA)
$hosts = @(
    @{ id = 1; name = 'zz-good'; host = '127.0.0.1'; user = 'bt-saved'; port = 22022; secret = $true },
    @{ id = 2; name = 'zz-wrong'; host = 'localhost'; user = 'bt-saved'; port = 22022; secret = $true },
    @{ id = 3; name = 'zz-ftps'; host = '127.0.0.1'; user = 'bt'; port = 2122; secret = $true; kind = 'ftp' })
[IO.File]::WriteAllText("$env:BLOODYTERM_DATA\hosts.json", (@{ version = 1; hosts = $hosts } | ConvertTo-Json -Depth 5))
# First without windows: ssh asks the program, which answers once and cuts the connection the second time.
function Invoke-Saved([string]$name, [bool]$turn) {
    $once = Join-Path ([IO.Path]::GetTempPath()) 'bt-once'
    if ($turn) { Set-Content $once '' } else { Remove-Item $once -ErrorAction SilentlyContinue }
    $vars = @{ SSH_ASKPASS = 'bloodyterm.exe'; PATH = "$env:PATH;$dir"; SSH_ASKPASS_REQUIRE = 'force'; BLOODYTERM_ASK = "bt-saved@${name}:22022"; BLOODYTERM_ASK_USER = 'bt-saved'; BLOODYTERM_ASK_HOST = $name; BLOODYTERM_ASK_PORT = '22022'; BLOODYTERM_ASK_ONCE = $once; BLOODYTERM_ASK_TTY = '' }
    $path = $env:PATH
    foreach ($k in $vars.Keys) { Set-Item "env:$k" $vars[$k] }
    $q = Start-Process ssh '-o', 'StrictHostKeyChecking=no', '-o', 'UserKnownHostsFile=NUL', '-o', 'PubkeyAuthentication=no', '-p', '22022', "bt-saved@$name", 'echo I am %USERNAME%' -PassThru -NoNewWindow -RedirectStandardOutput "$env:TEMP\bt-out" -RedirectStandardError "$env:TEMP\bt-err"
    [void]$q.Handle
    $ended = $q.WaitForExit(40000)
    if (-not $ended) { Stop-Process -Id $q.Id -Force }
    foreach ($k in $vars.Keys) { if ($k -ne 'PATH') { Remove-Item "env:$k" } }
    $env:PATH = $path
    "ended=$ended code=$($q.ExitCode) $(Get-Content "$env:TEMP\bt-out", "$env:TEMP\bt-err" | Out-String)"
}
$said = Invoke-Saved '127.0.0.1' $true
"With the saved password: $said"
if ($said -notmatch 'I am bt-saved') { throw 'ssh did not enter with the saved password' }
$said = Invoke-Saved 'localhost' $true
"With a wrong one: $said"
if ($said -notmatch 'ended=True code=255' -or $said -notmatch 'Permission denied') { throw 'A wrong saved password did not end the connection' }
$p = Start-Process "$dir\bloodyterm.exe" -PassThru
Start-Sleep 15
Get-Shot 'open'
if ($p.HasExited) { throw "BloodyTerm closed by itself with code $($p.ExitCode)" }
$mine = Get-CimInstance Win32_Process | Where-Object { $_.ExecutablePath -like "$dir\*" }
$mine | Select-Object ProcessId, Name, ExecutablePath | Format-Table | Out-String
if (-not ($mine | Where-Object Name -eq 'OpenConsole.exe')) { throw 'It is not using its console host' }
# Type in it: the file only appears if keyboard, console and shell all work.
$mark = Join-Path ([IO.Path]::GetTempPath()) 'bloodyterm-mark.txt'
$shell = New-Object -ComObject WScript.Shell
# After those questions Windows opens the Start menu, which would take the keys.
$shell.SendKeys('{ESC}')
Start-Sleep 2
# SendKeys sometimes leaves Ctrl or Shift down, and what is typed next arrives as ^E^C; or loses Shift, and Ctrl+Shift+N arrives as ^N.
Add-Type -Namespace Native -Name Keys -MemberDefinition '[DllImport("user32.dll")] public static extern void keybd_event(byte key, byte scan, uint f, UIntPtr e); [DllImport("user32.dll")] public static extern uint MapVirtualKey(uint key, uint kind);'
function Send-Chord([string]$keys) {
    $codes = foreach ($c in $keys.ToCharArray()) { switch ($c) { '^' { 0x11 } '+' { 0x10 } ',' { 0xBC } default { [int][char]::ToUpper($c) } } }
    foreach ($k in $codes) { [Native.Keys]::keybd_event($k, [Native.Keys]::MapVirtualKey($k, 0), 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 80 }
    [array]::Reverse($codes)
    foreach ($k in $codes) { [Native.Keys]::keybd_event($k, [Native.Keys]::MapVirtualKey($k, 0), 2, [UIntPtr]::Zero); Start-Sleep -Milliseconds 80 }
}
# One that was open from before.
function Close-Wsl {
    Get-CimInstance Win32_Process -Filter "Name = 'wsl.exe'" | ForEach-Object { $up = $_.ParentProcessId; "wsl was opened by $((Get-Process -Id $up -ErrorAction SilentlyContinue).Name) ($up)" }
    Get-Process wsl -ErrorAction SilentlyContinue | ForEach-Object { "Closing $($_.Name)"; Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue }
    Start-Sleep 1
}
function Set-Front {
    Close-Wsl
    if (-not $shell.AppActivate($p.Id)) { 'Windows did not bring BloodyTerm to the front' }
    Start-Sleep -Milliseconds 500
}
Set-Front
Start-Sleep 1
$shell.SendKeys("echo works > `"$mark`"~")
# The first command of a shell takes long on a slow machine.
foreach ($i in 1..30) { if (Test-Path $mark) { break }; Start-Sleep 1 }
Start-Sleep 1
Get-Shot 'typed'
if (-not (Test-Path $mark)) { Get-Process | Where-Object MainWindowHandle | Format-Table Id, Name, MainWindowTitle | Out-String; throw 'What was typed did not reach the shell' }
"Typed text reached the shell: $(Get-Content $mark)"
# Connect from the program, run something on the other side, and open its files.
$far = "$HOME\bt-ssh-mark.txt"
Set-Front
Send-Chord '^+n'
Start-Sleep 2
$shell.SendKeys('bt-trial')
Start-Sleep 1
$shell.SendKeys('~')
Start-Sleep 8
Set-Front
# A command typed without its first letter also creates the file, empty.
function Test-Answer([string]$path, [string]$like = '22022') { (Get-Content $path -ErrorAction SilentlyContinue | Out-String) -match $like }
# Only a shell opened by the SSH server knows this address, so another window cannot answer for it.
foreach ($try in 1..2) {
    $shell.SendKeys('echo {%}SSH_CONNECTION{%} > bt-ssh-mark.txt~')
    foreach ($i in 1..20) { if (Test-Answer $far) { break }; Start-Sleep 1 }
    if (Test-Answer $far) { break }
    # These machines sometimes lose the first letter that SendKeys sends.
    Get-Shot "ssh-try-$try"
    "The SSH session did not answer to what was typed, try $try"
    Set-Front
}
Start-Sleep 1
Get-Shot 'ssh'
if (-not (Test-Path $far)) { throw 'What was typed did not reach the SSH session' }
$answer = Get-Content $far | Out-String
if ($answer -notmatch '127\.0\.0\.1 \d+ 127\.0\.0\.1 22022') { throw "Another window took the keys instead of the SSH session: $answer" }
"The SSH session answered: $answer"
# Opens a session by its name and waits until something typed in it comes back as its user.
function Test-Saved([string]$name, [scriptblock]$between) {
    Set-Front
    Send-Chord '^+n'
    Start-Sleep 2
    $shell.SendKeys($name)
    Start-Sleep 1
    $shell.SendKeys('~')
    Start-Sleep 8
    & $between
    Set-Front
    foreach ($try in 1..2) {
        $shell.SendKeys("echo {%}USERNAME{%} {%}SSH_CONNECTION{%} > $name.txt~")
        foreach ($i in 1..20) { if (Test-Answer "C:\Users\bt-saved*\$name.txt" 'bt-saved .*22022') { break }; Start-Sleep 1 }
        if (Test-Answer "C:\Users\bt-saved*\$name.txt" 'bt-saved .*22022') { break }
        Get-Shot "$name-try-$try"
        "The session $name did not answer to what was typed, try $try"
        Set-Front
    }
    Start-Sleep 1
    Get-Shot $name
    $got = Get-Content "C:\Users\bt-saved*\$name.txt" -ErrorAction SilentlyContinue | Out-String
    if ($got -notmatch 'bt-saved .*22022') { throw "The session $name did not answer: $got" }
    "The session $name answered: $got"
}
# Dragging: a folder (the first row) from one pane to the other, and then a file and a folder from File Explorer.
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
Add-Type -Namespace Native -Name Mouse -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y); [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, UIntPtr e); [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr w, int x, int y, int width, int height, bool draw); [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr w, IntPtr after, int x, int y, int width, int height, uint f);'
function Move-Drag([int]$x, [int]$y, [int]$x2, [int]$y2, [string]$shot, [int[]]$via = @()) {
    [void][Native.Mouse]::SetCursorPos($x, $y)
    Start-Sleep -Milliseconds 400
    [Native.Mouse]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds 300
    $stops = @(, @($x, $y)); if ($via) { $stops += , $via }; $stops += , @($x2, $y2)
    foreach ($s in 1..($stops.Count - 1)) {
        $a = $stops[$s - 1]; $b = $stops[$s]
        foreach ($i in 1..30) {
            [void][Native.Mouse]::SetCursorPos($a[0] + ($b[0] - $a[0]) * $i / 30, $a[1] + ($b[1] - $a[1]) * $i / 30)
            # Only a move sent as input counts as dragging for some programs.
            [Native.Mouse]::mouse_event(1, 0, 0, 0, [UIntPtr]::Zero)
            Start-Sleep -Milliseconds 40
        }
    }
    Start-Sleep 1
    Get-Shot $shot
    [Native.Mouse]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero)
}
function Test-Far([string]$name, [string]$text) {
    foreach ($i in 1..15) { if (Test-Path "C:\Users\bt-saved*\$name") { break }; Start-Sleep 1 }
    Start-Sleep 1
    $got = Get-Content "C:\Users\bt-saved*\$name" -ErrorAction SilentlyContinue | Out-String
    $got.Trim() -eq $text
}
$here = "$HOME\.aaa"
[void](New-Item -ItemType Directory -Force $here)
Set-Content "$here\pane.txt" 'from the other pane'
[void](New-Item -ItemType Directory -Force "$here\inner")
Set-Content "$here\inner\leaf.txt" 'two folders down'
$big = "zz $([char]0xF1).bin"
$bytes = New-Object byte[] 30000000
(New-Object Random 7).NextBytes($bytes)
[IO.File]::WriteAllBytes("$here\$big", $bytes)
# Whether a folder has the same three files, waiting for the copy to end.
function Test-Same([string]$there, [string]$from = $here) {
    foreach ($i in 1..45) {
        Start-Sleep 1
        $bad = 'pane.txt', 'inner\leaf.txt', $big | Where-Object {
            $a = Get-FileHash -LiteralPath "$from\$_" -ErrorAction SilentlyContinue; $b = Get-FileHash -LiteralPath "$there\$_" -ErrorAction SilentlyContinue
            -not $a -or -not $b -or $a.Hash -ne $b.Hash
        }
        if (-not $bad) { return $true }
    }
    $false
}
$drag = Join-Path ([IO.Path]::GetTempPath()) 'bt-drag'
$odd = "a$([char]0xF1)o.txt"
[void](New-Item -ItemType Directory -Force "$drag\zfolder")
Set-Content "$drag\zfolder\inside.txt" 'inside a folder'
Set-Content "$drag\$odd" 'from Explorer'
Test-Saved 'zz-good' {}
# Connections that drop: the program has to come back by itself, and to stay out after logging out.
function Get-Entered([string]$what) {
    @(Get-WinEvent -FilterHashtable @{ LogName = 'OpenSSH/Operational' } -ErrorAction SilentlyContinue | Where-Object Message -Match "$what password for bt-saved from 127").Count
}
function Stop-Sessions {
    $main = (Get-CimInstance Win32_Service -Filter "Name='sshd'").ProcessId
    foreach ($q in Get-Process sshd, sshd-session -ErrorAction SilentlyContinue) { if ($q.Id -ne $main) { Stop-Process -Id $q.Id -Force -ErrorAction SilentlyContinue } }
}
function Test-Back([string]$file) {
    foreach ($i in 1..50) { if ((Get-Entered 'Accepted') -gt $entered) { break }; Start-Sleep 1 }
    Start-Sleep 5
    foreach ($try in 1..2) {
        Set-Front
        $shell.SendKeys("echo {%}USERNAME{%} {%}SSH_CONNECTION{%} > $file.txt~")
        # The key that holds Shift gets lost sometimes too, and then the name of the user does not arrive.
        foreach ($i in 1..15) { if (Test-Answer "C:\Users\bt-saved*\$file.txt" 'bt-saved .*22022') { break }; Start-Sleep 1 }
        if (Test-Answer "C:\Users\bt-saved*\$file.txt" 'bt-saved .*22022') { break }
        "The session did not answer after $file, try $try"
    }
    Get-Shot $file
    $got = Get-Content "C:\Users\bt-saved*\$file.txt" -ErrorAction SilentlyContinue | Out-String
    if ($got -notmatch 'bt-saved .*22022') { throw "The session did not come back after $file" }
    if ($got -eq $script:last) { throw "The session never dropped in $file" }
    $script:last = $got
    $now = Get-Entered 'Accepted'
    "Came back after ${file}: $($got.Trim()), passwords sent: $($now - $entered)"
    if ($now - $entered -ne 1) { throw "The password was not sent exactly once after $file" }
}
$script:last = Get-Content 'C:\Users\bt-saved*\zz-good.txt' | Out-String
$wrong = Get-Entered 'Failed'
$entered = Get-Entered 'Accepted'
Stop-Sessions
Start-Sleep -Milliseconds 700
Get-Shot 'drop-said'
Test-Back 'drop-cut'
# What was on the screen before the cut has to be in the history.
[void][Native.Mouse]::SetCursorPos(600, 300)
Start-Sleep -Milliseconds 300
foreach ($i in 1..8) { [Native.Mouse]::mouse_event(0x800, 0, 0, 120, [UIntPtr]::Zero); Start-Sleep -Milliseconds 100 }
Start-Sleep 1
Get-Shot 'drop-history'
$entered = Get-Entered 'Accepted'
Stop-Service sshd -Force
Stop-Sessions
Start-Sleep 12
Get-Shot 'drop-refused'
Start-Service sshd
Test-Back 'drop-server'
# With a full-screen program open, as vim would be.
$esc = [char]27
$home2 = (Resolve-Path 'C:\Users\bt-saved*').Path
[IO.File]::WriteAllText("$home2\bt-alt.cmd", "@echo on > bt-alt.txt`r`n@echo ${esc}[?1049h${esc}[2J${esc}[12;1Hfull screen${esc}[3;1H`r`n@pause >nul`r`n")
$entered = Get-Entered 'Accepted'
Set-Front
$shell.SendKeys('bt-alt.cmd~')
Start-Sleep 4
Get-Shot 'drop-alt-before'
if (-not (Test-Path "$home2\bt-alt.txt")) { throw 'The full-screen program did not open' }
Stop-Sessions
Start-Sleep -Milliseconds 700
Get-Shot 'drop-alt-said'
Test-Back 'drop-alt'
# Logging out with 255, the code of a dropped connection. Windows' server loses the code of a session with a terminal, so this one has none.
function Get-Code { @(Get-CimInstance Win32_Process -Filter "Name='ssh.exe'" | Where-Object CommandLine -Match 'bt-code') }
Set-Front
Send-Chord '^+n'
Start-Sleep 2
$shell.SendKeys('bt-code')
Start-Sleep 1
$shell.SendKeys('~')
Start-Sleep 8
if (-not (Get-Code).Count) { Get-Shot 'drop-code'; throw 'The session bt-code did not open' }
foreach ($try in 1..2) {
    Set-Front
    $shell.SendKeys('exit 255~')
    foreach ($i in 1..10) { if (-not (Get-Code).Count) { break }; Start-Sleep 1 }
    if (-not (Get-Code).Count) { break }
}
foreach ($i in 1..10) { if ((Get-Code).Count) { Get-Shot 'drop-exit'; throw 'It connected again after logging out with 255, or never left' }; Start-Sleep 1 }
Get-Shot 'drop-exit'
'Stayed out after logging out with 255'
Set-Front
$shell.SendKeys('~')
foreach ($i in 1..15) { if ((Get-Code).Count) { break }; Start-Sleep 1 }
Start-Sleep 5
Get-Shot 'drop-enter'
# If the tab had closed instead of waiting, Enter would have opened nothing.
if (-not (Get-Code).Count) { throw 'Enter did not connect again' }
'Enter connected again'
# The same session, now cut: only what ssh says is different.
$was = (Get-Code).ProcessId
Stop-Sessions
foreach ($i in 1..30) { $now = (Get-Code).ProcessId; if ($now -and $now -ne $was) { break }; Start-Sleep 1 }
Start-Sleep 6
Get-Shot 'drop-code-cut'
if (-not $now -or $now -eq $was) { throw 'The session without a terminal did not come back after a cut' }
'The same session came back after a cut'
foreach ($try in 1..2) {
    Set-Front
    $shell.SendKeys('exit 0~')
    foreach ($i in 1..10) { if (-not (Get-Code).Count) { break }; Start-Sleep 1 }
    if (-not (Get-Code).Count) { break }
}
Start-Sleep 2
Get-Shot 'drop-closed'
if ((Get-Entered 'Failed') -ne $wrong) { throw 'A password was rejected while reconnecting' }
Set-Front
Send-Chord '^+u'
Start-Sleep 8
Set-Front
Get-Shot 'zz-good-files'
Move-Drag 160 140 760 420 'drag-panes'
if (-not (Test-Far '.aaa\pane.txt' 'from the other pane')) { Get-Shot 'drag-failed'; throw 'What was dragged from the other pane did not reach the server' }
'Dragged from the other pane'
$far = (Resolve-Path 'C:\Users\bt-saved*\.aaa').Path
if (-not (Test-Same $far)) { throw 'The folder dragged from the other pane is not the same on the server' }
$root = [System.Windows.Automation.AutomationElement]::RootElement
$by = { param($prop, $value) New-Object System.Windows.Automation.PropertyCondition $prop, $value }
$ae = [System.Windows.Automation.AutomationElement]
function Open-Explorer([string]$path) {
    Start-Process explorer.exe $path
    $leaf = Split-Path $path -Leaf
    foreach ($i in 1..20) {
        Start-Sleep 1
        $w = $root.FindAll('Children', (& $by $ae::ClassNameProperty 'CabinetWClass')) | Where-Object { $_.Current.Name -like "*$leaf*" } | Select-Object -First 1
        if ($w) { return $w }
    }
    Get-Shot 'drag-failed'
    throw "File Explorer did not open $leaf"
}
$window = Open-Explorer $drag
[void][Native.Mouse]::MoveWindow([IntPtr]$window.Current.NativeWindowHandle, 0, 60, 500, 600, $true)
Start-Sleep 3
# Large icons: in the list, only the name can be dragged, and it may be scrolled out of sight.
Close-Wsl
foreach ($w in (New-Object -ComObject Shell.Application).Windows()) {
    if ($w.HWND -eq $window.Current.NativeWindowHandle) { $w.Document.CurrentViewMode = 1; $w.Document.IconSize = 96 }
}
Start-Sleep 2
Get-Shot 'explorer'
foreach ($name in $odd, 'zfolder') {
    $folder = $name -eq 'zfolder'
    $done = $false
    # Another window of Windows may get in the way.
    foreach ($try in 1..3) {
        Close-Wsl
        # Windows may hide the extension.
        $item = $window.FindAll('Descendants', (& $by $ae::ControlTypeProperty ([System.Windows.Automation.ControlType]::ListItem))) | Where-Object { $_.Current.Name -in $name, $name.Replace('.txt', '') } | Select-Object -First 1
        if (-not $item) { Get-Shot 'drag-failed'; throw "File Explorer does not show $name" }
        $box = $item.Current.BoundingRectangle
        "Dragging $name from $box, try $try"
        Move-Drag ([int]($box.X + $box.Width / 2)) ([int]($box.Y + $box.Height / 2)) 760 420 "drag-explorer-$(if ($folder) { 'folder' } else { 'file' })"
        $done = if ($folder) { Test-Far 'zfolder\inside.txt' 'inside a folder' } else { Test-Far $odd 'from Explorer' }
        if ($done) { break }
    }
    if (-not $done) { Get-Shot 'drag-failed'; throw "$name did not reach the server from File Explorer" }
    if (-not (Test-Path "$drag\$name")) { throw "Dragging took $name away from its folder" }
    "Dragged from File Explorer: $name"
}
$window.GetCurrentPattern([System.Windows.Automation.WindowPattern]::Pattern).Close()
Start-Sleep 1
Set-Front
Get-Shot 'drag-after'
# From the server to File Explorer, which stays above BloodyTerm: a folder, and then everything checked inside it.
$out = Join-Path ([IO.Path]::GetTempPath()) 'bt-dropped'
[void](New-Item -ItemType Directory -Force $out)
$window = Open-Explorer $out
[void][Native.Mouse]::SetWindowPos([IntPtr]$window.Current.NativeWindowHandle, [IntPtr](-1), 0, 60, 500, 600, 0x40)
Start-Sleep 2
Set-Front
Move-Drag 760 140 380 450 'drag-out-folder'
# The program deletes its folder at the end, so whether it began to download is only seen now.
foreach ($i in 1..10) { $began = Get-ChildItem "$env:TEMP\BloodyTerm-drag-*" -Force; if ($began) { break }; Start-Sleep -Milliseconds 100 }
"Dropped on File Explorer, began to download: $([bool]$began)"
Get-Shot 'drag-out-copying'
if (-not (Test-Same "$out\.aaa")) { Get-Shot 'drag-failed'; Get-ChildItem $out, "$env:TEMP\BloodyTerm-drag-*" -Recurse -Force | Format-Table FullName, Length | Out-String -Width 200; throw 'The folder dragged to File Explorer is not the same' }
'Dragged to File Explorer: a folder'
# Clicking a folder opens it.
function Invoke-Click([int]$x, [int]$y) {
    [void][Native.Mouse]::SetCursorPos($x, $y)
    Start-Sleep -Milliseconds 300
    foreach ($f in 2, 4) { [Native.Mouse]::mouse_event($f, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 100 }
    Start-Sleep 2
}
Invoke-Click 760 140
Invoke-Click 563 662
Move-Drag 760 168 380 450 'drag-out-several'
if (-not (Test-Same $out)) { Get-Shot 'drag-failed'; Get-ChildItem $out, "$env:TEMP\BloodyTerm-drag-*" -Recurse -Force | Format-Table FullName, Length | Out-String -Width 200; throw 'What was checked and dragged to File Explorer is not the same' }
'Dragged to File Explorer: everything checked'
Get-Shot 'drag-out-after'
$window.GetCurrentPattern([System.Windows.Automation.WindowPattern]::Pattern).Close()
Start-Sleep 1
Set-Front
# Out of the window, back in, and dropped on this computer's side.
Move-Drag 760 168 160 420 'drag-out-back' 740, 750
if (-not (Test-Same $HOME)) { Get-Shot 'drag-failed'; throw 'What left the window and came back did not reach this computer' }
'Dragged out of the window and back to the other pane'
if (-not (Test-Same $far)) { throw 'Dragging out changed the files of the server' }
$left = Get-ChildItem "$env:TEMP\BloodyTerm-drag-*" -Force
if ($left) { throw "The temporary folder was not deleted: $left" }
# Presses something of BloodyTerm by its name.
function Invoke-Named([string]$name) {
    $p.Refresh()
    $w = $ae::FromHandle($p.MainWindowHandle)
    foreach ($i in 1..15) {
        $e = $w.FindFirst('Descendants', (& $by $ae::NameProperty $name))
        if ($e) { break }
        Start-Sleep 1
    }
    if (-not $e) {
        Get-Shot 'named-failed'
        "On screen: $(($w.FindAll('Descendants', [System.Windows.Automation.Condition]::TrueCondition) | ForEach-Object { $_.Current.Name }) -join ' | ')"
        throw "BloodyTerm does not show $name"
    }
    $r = $e.Current.BoundingRectangle
    Invoke-Click ([int]($r.X + $r.Width / 2)) ([int]($r.Y + $r.Height / 2))
}
# Renaming, on this computer's side and on the server's. Both show the same folder, with pane.txt in the second row.
Invoke-Click 160 140
foreach ($side in @(31, $here), @(537, $far)) {
    Invoke-Click $side[0] 168
    Get-Shot "rename-$($side[0])"
    Invoke-Named 'Rename'
    $shell.SendKeys('{BACKSPACE 8}')
    $shell.SendKeys('renamed.txt~')
    foreach ($i in 1..10) { if (Test-Path "$($side[1])\renamed.txt") { break }; Start-Sleep 1 }
    if (-not (Test-Path "$($side[1])\renamed.txt") -or (Test-Path "$($side[1])\pane.txt")) { Get-Shot 'rename-failed'; throw "Renaming did not work in $($side[1])" }
    Rename-Item "$($side[1])\renamed.txt" 'pane.txt'
    "Renamed in $($side[1])"
}
Invoke-Click 32 106
$shell.SendKeys('{ESC}')
Start-Sleep 1
# FTP with encryption: accept the certificate, and copy a folder there and back.
Set-Front
Send-Chord '^+n'
Start-Sleep 2
$shell.SendKeys('zz-ftps')
Start-Sleep 1
$shell.SendKeys('~')
Start-Sleep 6
Set-Front
Get-Shot 'ftps-certificate'
Invoke-Named 'Accept it'
Start-Sleep 5
Get-Shot 'ftps-open'
Move-Drag 160 140 760 420 'ftps-up'
if (-not (Test-Same "$ftp\.aaa")) { Get-Shot 'ftps-failed'; Get-Content "$pem.log" -Tail 60; throw 'The folder is not the same on the FTP server' }
'Uploaded over FTPS'
$was = "$here-was"
Rename-Item $here $was
Invoke-Named 'Refresh'
Move-Drag 760 140 160 420 'ftps-down'
if (-not (Test-Same $here $was)) { Get-Shot 'ftps-failed'; Get-Content "$pem.log" -Tail 60; throw 'The folder that came back from the FTP server is not the same' }
'Downloaded over FTPS'
"Data that continued the TLS session: $((Select-String -LiteralPath "$pem.log" -Pattern 'the data continues').Count), refused: $((Select-String -LiteralPath "$pem.log" -Pattern 'does not continue').Count)"
# The arrow that goes up one folder on this computer's side.
[void][Native.Mouse]::SetCursorPos(32, 106)
Start-Sleep -Milliseconds 300
foreach ($f in 2, 4) { [Native.Mouse]::mouse_event($f, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 100 }
Start-Sleep 2
Get-Shot 'folder-up'
$shell.SendKeys('{ESC}')
Start-Sleep 1
# The other one asks in the terminal: first about a server never seen, and then for the password, since the saved one is wrong.
Test-Saved 'zz-wrong' {
    Get-Shot 'zz-asks-host'
    Set-Front
    $shell.SendKeys('yes~')
    Start-Sleep 8
    Get-Shot 'zz-asks-password'
    Set-Front
    $shell.SendKeys("$pass~")
    Start-Sleep 8
}
Set-Front
Send-Chord '^+u'
Start-Sleep 10
Set-Front
Get-Shot 'zz-wrong-files'
$shell.SendKeys('{ESC}')
Start-Sleep 1
# What was typed in the dialog replaced the wrong password once it let us in: after closing the program, nobody types it again.
$log = @{ LogName = 'OpenSSH/Operational' }
function Get-Failed { @(Get-WinEvent -FilterHashtable $log | Where-Object Message -Match 'Failed password for bt-saved').Count }
$before = Get-Failed
Remove-Item 'C:\Users\bt-saved*\zz-wrong.txt'
Stop-Process -Id $p.Id
Start-Sleep 3
$p = Start-Process "$dir\bloodyterm.exe" -PassThru
Start-Sleep 20
Get-Shot 'zz-again'
Test-Saved 'zz-wrong' {}
if ((Get-Failed) -ne $before) { throw 'The password saved from the dialog was rejected' }
'The password saved from the dialog lasted after closing the program'
Set-Front
Send-Chord '^+u'
Start-Sleep 6
Set-Front
Get-Shot 'files'
$shell.SendKeys('{ESC}')
Start-Sleep 1
. "$PSScriptRoot\telnet-test.ps1" -Serial $Serial
Set-Front
Send-Chord '^,'
Start-Sleep 3
Get-Shot 'settings'
# The list of installed fonts, from the Terminal page. The window fills the screen of these machines.
foreach ($at in @(50, 171), @(747, 239)) {
    [void][Native.Mouse]::SetCursorPos($at[0], $at[1])
    Start-Sleep -Milliseconds 300
    foreach ($f in 2, 4) { [Native.Mouse]::mouse_event($f, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 100 }
    Start-Sleep 2
}
Get-Shot 'fonts'
$shell.SendKeys('{ESC}')
Start-Sleep 2
# The version, on screen and copied.
Invoke-Named 'About'
Start-Sleep 2
Get-Shot 'about'
Invoke-Named 'Copy version'
Start-Sleep 1
$version = [regex]::Match((Get-Content -Raw "$PSScriptRoot\..\package.blood"), '(?m)^\s*version: "(.*)"').Groups[1].Value
$copied = Get-Clipboard -Raw
if ($copied -ne "BloodyTerm $version, Windows, $($env:PROCESSOR_ARCHITECTURE.ToLower())") { Get-Shot 'about-failed'; throw "About copied: $copied" }
"About copied: $copied"
Start-Sleep 1
. "$PSScriptRoot\scripts-test.ps1"
Stop-Process -Id $p.Id
if ($no) { Remove-Item $no }
Stop-Service sshd
Stop-Process -Id $ftpd.Id
cmdkey '/delete:BloodyTerm:ftps://bt@127.0.0.1:2122'
Remove-Item $pem, "$pem.key", "$pem.crt"
Remove-LocalUser bt-saved
foreach ($name in '127.0.0.1', 'localhost') { cmdkey "/delete:BloodyTerm:bt-saved@${name}:22022" }
Start-Sleep 2
$p = Start-Process "$dir\unins000.exe" '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART' -PassThru -Wait
Start-Sleep 3
if (Test-Path "$dir\bloodyterm.exe") { throw 'The uninstaller left the program' }
'Installed, opened, typed and uninstalled'
