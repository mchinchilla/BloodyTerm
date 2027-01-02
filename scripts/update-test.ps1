# Tries on a throwaway Windows what scripts/setup-test.ps1 does not: a video card that refuses the shaders, and a version from before
# that updates itself. Old is the folder that scripts/old-version.sh makes, with d3d12.dll from scripts/broken-card.c.
param([Parameter(Mandatory)][string]$Setup, [Parameter(Mandatory)][string]$Old, [string]$Shots = 'shots')
$ErrorActionPreference = 'Stop'
[void](New-Item -ItemType Directory -Force $Shots)
$Shots = (Resolve-Path $Shots).Path
$Old = (Resolve-Path $Old).Path
$dir = "$env:LOCALAPPDATA\Programs\BloodyTerm"
$where = @()
# On x64, a folder with every symbol that can break a path.
if ($env:PROCESSOR_ARCHITECTURE -eq 'AMD64') { $dir = "$env:LOCALAPPDATA\Jos$([char]0xE9) & P$([char]0xE9)rez (x86) 100%"; $where = @("/DIR=`"$dir`"") }
$exe = "$dir\bloodyterm.exe"
Add-Type -AssemblyName System.Windows.Forms, System.Drawing, UIAutomationClient, UIAutomationTypes
Add-Type -Namespace Native -Name Mouse -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y); [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, UIntPtr e);'
$ae = [System.Windows.Automation.AutomationElement]
$shell = New-Object -ComObject WScript.Shell
function Get-Shot([string]$name) {
    $s = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    $b = New-Object System.Drawing.Bitmap $s.Width, $s.Height
    [System.Drawing.Graphics]::FromImage($b).CopyFromScreen(0, 0, 0, 0, $b.Size)
    $b.Save("$Shots\$name.png")
}
function Stop-Trial([string]$why) { Get-Shot 'failed'; Get-Process | Where-Object MainWindowTitle | Format-Table Id, Name, MainWindowTitle | Out-String | Out-Host; throw $why }
# The windows of BloodyTerm, not its helpers.
function Get-Main { Get-Process bloodyterm -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1 }
function Wait-Main([int]$not = 0, [int]$seconds = 60) {
    foreach ($i in 1..($seconds * 2)) { $p = Get-Main; if ($p -and $p.Id -ne $not) { return $p }; Start-Sleep -Milliseconds 500 }
    Stop-Trial 'BloodyTerm has no window'
}
function Find-Named($p, [string]$name, [int]$seconds = 15) {
    # Blood gives the text of a button as its help, and the name that it has inside the program as its name.
    $is = New-Object System.Windows.Automation.OrCondition @($ae::NameProperty, $ae::HelpTextProperty | ForEach-Object { New-Object System.Windows.Automation.PropertyCondition $_, $name })
    foreach ($i in 1..($seconds * 2)) {
        $p.Refresh()
        if ($p.MainWindowHandle -ne 0) { $e = $ae::FromHandle($p.MainWindowHandle).FindFirst('Descendants', $is); if ($e) { return $e } }
        Start-Sleep -Milliseconds 500
    }
}
function Invoke-Named($p, [string]$name, [int]$seconds = 15) {
    $e = Find-Named $p $name $seconds
    if (-not $e) {
        "On screen: $(($ae::FromHandle($p.MainWindowHandle).FindAll('Descendants', [System.Windows.Automation.Condition]::TrueCondition) | ForEach-Object { "$($_.Current.Name)=$($_.Current.HelpText)" }) -join ' | ')" | Out-Host
        Stop-Trial "BloodyTerm does not show $name"
    }
    [void]$shell.AppActivate($p.Id)
    Start-Sleep -Milliseconds 500
    $r = $e.Current.BoundingRectangle
    [void][Native.Mouse]::SetCursorPos([int]($r.X + $r.Width / 2), [int]($r.Y + $r.Height / 2))
    Start-Sleep -Milliseconds 300
    foreach ($f in 2, 4) { [Native.Mouse]::mouse_event($f, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 100 }
}
function Test-Shell($p, [string]$say) {
    $mark = Join-Path ([IO.Path]::GetTempPath()) "bt-$([Guid]::NewGuid().ToString('N')).txt"
    foreach ($try in 1..3) {
        [void]$shell.AppActivate($p.Id)
        Start-Sleep 1
        # Blood's windows keep 256 events of the keyboard, about 85 letters, and lose the ones that arrive all at once beyond that.
        $shell.SendKeys('{ESC}')
        foreach ($part in [regex]::Matches("$say > `"$mark`"", '.{1,20}').Value) { $shell.SendKeys(($part -replace '[+^%~(){}[\]]', '{$0}')); Start-Sleep -Milliseconds 400 }
        $shell.SendKeys('~')
        foreach ($i in 1..20) { if (Test-Path $mark) { Start-Sleep 1; return (Get-Content $mark -Raw) }; Start-Sleep 1 }
    }
    Stop-Trial 'What was typed did not reach the shell'
}
# What opens by itself on these machines and takes the keys.
Get-Process WWAHost, CloudExperienceHost*, UserOOBEBroker, msedgewebview2, wsl -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
$q = Start-Process $Setup (@('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART') + $where) -PassThru -Wait
if ($q.ExitCode) { throw "The setup ended with $($q.ExitCode)" }
if (Get-Main) { throw 'The setup opened the program without being asked' }
$now = (Get-FileHash $exe).Hash

# 1. A card that refuses the shaders.
$env:BLOODYTERM_DATA = Join-Path ([IO.Path]::GetTempPath()) 'bt-card'
$env:BLOODYTERM_NO_UPDATES = '1'
$env:BT_CARD_LOG = Join-Path ([IO.Path]::GetTempPath()) 'bt-card.log'
Copy-Item "$Old\d3d12.dll" $dir
[void](Start-Process $exe -PassThru)
$p = Wait-Main
Start-Sleep 5
Get-Shot 'card'
$log = Get-Content $env:BT_CARD_LOG
"The card refused $(@($log -eq 'refused').Count) and then made $(@($log -eq 'made').Count)"
if (-not ($log -eq 'refused') -or -not ($log -eq 'made')) { throw 'The card of the trial did nothing' }
$said = Test-Shell $p 'echo "warp=$env:BLOOD_UI_FORCE_WARP"'
"The shell inherited: $($said.Trim())"
if ($said.Trim() -ne 'warp=') { throw 'The shells inherit the order to draw with the processor' }
Invoke-Named $p 'Settings'
Start-Sleep 1
Invoke-Named $p 'About'
if (-not (Find-Named $p 'The video card could not draw this window, so the processor is doing it. Updating the driver of the card may fix it.')) { Stop-Trial 'About does not tell that the card failed' }
Get-Shot 'card-about'
Stop-Process -Id $p.Id
Start-Sleep 2
Remove-Item "$dir\d3d12.dll"
'It opens with a card that refuses the shaders'

# 2. A version from before finds this one, downloads it and installs it.
Remove-Item env:BLOODYTERM_NO_UPDATES
$env:BLOODYTERM_DATA = Join-Path ([IO.Path]::GetTempPath()) "bt & da$([char]0xF1)a update"
$env:BLOODYTERM_UPDATE_URL = 'http://127.0.0.1:8971'
$web = Start-Process python '-m', 'http.server', '8971', '--bind', '127.0.0.1', '-d', "`"$Old\web`"" -PassThru -WindowStyle Hidden
Copy-Item "$Old\old.exe" $exe -Force
$was = (Get-FileHash $exe).Hash
if ($was -eq $now) { throw 'The old version is the same program' }
[void](Start-Process $exe -PassThru)
$p = Wait-Main
# It looks by itself after 20 seconds.
if (-not (Find-Named $p 'Restart to update' 90)) { Stop-Trial 'It did not find the update by itself' }
Get-Shot 'update-ready'
Invoke-Named $p 'Restart to update'
if (-not $p.WaitForExit(20000)) { Stop-Trial 'It did not close to update' }
$q = Wait-Main $p.Id 120
Start-Sleep 5
Get-Shot 'update-done'
if ((Get-FileHash $exe).Hash -ne $now) { Stop-Trial 'The program was not replaced' }
$note = Get-Content "$env:BLOODYTERM_DATA\update.json" -Raw
"It remembers: $note"
if ($note -notmatch '"trying":""') { Stop-Trial 'It does not know that it was updated' }
# The setup opens the program before it ends, so its file may be deleted 20 seconds later.
foreach ($i in 1..40) { if (-not (Test-Path "$env:BLOODYTERM_DATA\updates")) { break }; Start-Sleep 1 }
if (Test-Path "$env:BLOODYTERM_DATA\updates") { Stop-Trial 'It did not delete what it downloaded' }
$said = Test-Shell $q 'echo updated'
"It updated itself and its shell works: $($said.Trim())"
Stop-Process -Id $q.Id
Start-Sleep 2

# 3. If a file cannot be replaced, everything stays as it was and the old version opens again. Without the note, it has to look again.
Remove-Item "$env:BLOODYTERM_DATA\update.json"
Copy-Item "$Old\old.exe" $exe -Force
[void](Start-Process $exe -PassThru)
$p = Wait-Main
if (-not (Find-Named $p 'Restart to update' 90)) { Stop-Trial 'It did not find the update the second time' }
$held = [IO.File]::Open("$dir\LICENSE", 'Open', 'Read', 'Read')
Invoke-Named $p 'Restart to update'
if (-not $p.WaitForExit(20000)) { Stop-Trial 'It did not close to update the second time' }
$q = Wait-Main $p.Id 120
Start-Sleep 3
Get-Shot 'update-failed'
$held.Close()
if ((Get-FileHash $exe).Hash -ne $was) { Stop-Trial 'A failed update changed the program' }
Invoke-Named $q 'Settings'
Start-Sleep 1
Invoke-Named $q 'About'
if (-not (Find-Named $q 'The update could not be installed' 5)) { Stop-Trial 'It does not tell that the update failed' }
Get-Shot 'update-failed-about'
'A failed update leaves the version from before, which tells it'
Stop-Process -Id $q.Id, $web.Id
Start-Sleep 2
$q = Start-Process "$dir\unins000.exe" '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART' -PassThru -Wait
