# Installs a setup, opens the program, checks that a shell runs inside, and uninstalls it. For a throwaway machine.
param([Parameter(Mandatory)][string]$Setup, [string]$Shots = 'shots')
$ErrorActionPreference = 'Stop'
[void](New-Item -ItemType Directory -Force $Shots)
$Shots = (Resolve-Path $Shots).Path
$dir = "$env:LOCALAPPDATA\Programs\BloodyTerm"
function Get-Shot([string]$name) {
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    $s = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    $b = New-Object System.Drawing.Bitmap $s.Width, $s.Height
    [System.Drawing.Graphics]::FromImage($b).CopyFromScreen(0, 0, 0, 0, $b.Size)
    $b.Save("$Shots\$name.png")
}
$p = Start-Process $Setup '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', "/LOG=$Shots\install.log" -PassThru -Wait
if ($p.ExitCode) { throw "The setup ended with $($p.ExitCode)" }
foreach ($f in 'bloodyterm.exe', 'conpty.dll', 'OpenConsole.exe', 'assets\fonts\VeinSans-Regular.ttf', 'assets\modules\PSReadLine') {
    if (-not (Test-Path "$dir\$f")) { throw "$f was not installed" }
}
if (-not (Test-Path "$([Environment]::GetFolderPath('Programs'))\BloodyTerm.lnk")) { throw 'There is no Start menu entry' }
# A fresh ARM64 runner covers the desktop with Windows' own first-run questions, which also take the keyboard.
Get-Process WWAHost, CloudExperienceHost*, UserOOBEBroker, msedgewebview2 -ErrorAction SilentlyContinue | ForEach-Object { "Closing $($_.Name)"; Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue }
$env:BLOODYTERM_DATA = Join-Path ([IO.Path]::GetTempPath()) 'bloodyterm-data'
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
if (-not $shell.AppActivate($p.Id)) { 'Windows did not bring BloodyTerm to the front' }
Start-Sleep 1
$shell.SendKeys("echo works > `"$mark`"~")
# The first command of a shell takes long on a slow machine.
foreach ($i in 1..30) { if (Test-Path $mark) { break }; Start-Sleep 1 }
Start-Sleep 1
Get-Shot 'typed'
if (-not (Test-Path $mark)) { Get-Process | Where-Object MainWindowHandle | Format-Table Id, Name, MainWindowTitle | Out-String; throw 'What was typed did not reach the shell' }
"Typed text reached the shell: $(Get-Content $mark)"
$shell.SendKeys('^,')
Start-Sleep 3
Get-Shot 'settings'
# The list of installed fonts, from the Terminal page. The window fills the screen of these machines.
Add-Type -Namespace Native -Name Mouse -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y); [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, UIntPtr e);'
foreach ($at in @(50, 171), @(747, 239)) {
    [void][Native.Mouse]::SetCursorPos($at[0], $at[1])
    Start-Sleep -Milliseconds 300
    foreach ($f in 2, 4) { [Native.Mouse]::mouse_event($f, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 100 }
    Start-Sleep 2
}
Get-Shot 'fonts'
Stop-Process -Id $p.Id
Start-Sleep 2
$p = Start-Process "$dir\unins000.exe" '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART' -PassThru -Wait
Start-Sleep 3
if (Test-Path "$dir\bloodyterm.exe") { throw 'The uninstaller left the program' }
'Installed, opened, typed and uninstalled'
