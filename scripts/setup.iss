; Windows installer (Inno Setup 6). scripts\setup.ps1 runs it with Arch and Version.
; It installs for the current user, so it does not ask for an administrator.
#define Root ".."
[Setup]
AppId={{6B1C0C52-7C0B-4D0E-9E55-0D3B6E1F2A77}
AppName=BloodyTerm
AppVersion={#Version}
AppPublisher=BloodyTerm contributors
AppPublisherURL=https://github.com/mchinchilla/BloodyTerm
AppSupportURL=https://github.com/mchinchilla/BloodyTerm/issues
VersionInfoVersion={#Version}
PrivilegesRequired=lowest
DefaultDirName={localappdata}\Programs\BloodyTerm
DisableProgramGroupPage=yes
DisableDirPage=auto
LicenseFile={#Root}\LICENSE
SetupIconFile={#Root}\brand\bloodyterm.ico
UninstallDisplayIcon={app}\bloodyterm.exe
UninstallDisplayName=BloodyTerm
OutputDir={#Root}\build\release
OutputBaseFilename=BloodyTerm-{#Version}-windows-{#Arch}-setup
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
; Windows 10 1809 is the first one with pseudoconsoles.
MinVersion=10.0.17763
#if Arch == "arm64"
ArchitecturesAllowed=arm64
ArchitecturesInstallIn64BitMode=arm64
#else
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
#endif
CloseApplications=yes
ChangesAssociations=yes

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "es"; MessagesFile: "compiler:Languages\Spanish.isl"
Name: "pt"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"
Name: "fr"; MessagesFile: "compiler:Languages\French.isl"
Name: "de"; MessagesFile: "compiler:Languages\German.isl"

[CustomMessages]
en.OpenHere=Open in BloodyTerm
es.OpenHere=Abrir en BloodyTerm
pt.OpenHere=Abrir no BloodyTerm
fr.OpenHere=Ouvrir dans BloodyTerm
de.OpenHere=In BloodyTerm öffnen
en.FolderMenu=Add "Open in BloodyTerm" to the right-click menu of folders
es.FolderMenu=Agregar "Abrir en BloodyTerm" al menú contextual de las carpetas
pt.FolderMenu=Adicionar "Abrir no BloodyTerm" ao menu de contexto das pastas
fr.FolderMenu=Ajouter « Ouvrir dans BloodyTerm » au menu contextuel des dossiers
de.FolderMenu=„In BloodyTerm öffnen“ zum Kontextmenü von Ordnern hinzufügen

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; Flags: unchecked
Name: "foldermenu"; Description: "{cm:FolderMenu}"

[Files]
; The program goes last: a setup that fails does not give back what it replaced, and this way the version from before stays and tells it.
Source: "{#Root}\build\windows-{#Arch}\*"; DestDir: "{app}"; Excludes: "\bloodyterm.exe"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "{#Root}\build\windows-{#Arch}\bloodyterm.exe"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{userprograms}\BloodyTerm"; Filename: "{app}\bloodyterm.exe"
Name: "{userdesktop}\BloodyTerm"; Filename: "{app}\bloodyterm.exe"; Tasks: desktopicon

[Registry]
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\App Paths\bloodyterm.exe"; ValueType: string; ValueData: "{app}\bloodyterm.exe"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\Directory\shell\BloodyTerm"; ValueType: string; ValueData: "{cm:OpenHere}"; Tasks: foldermenu; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\Directory\shell\BloodyTerm"; ValueType: string; ValueName: "Icon"; ValueData: "{app}\bloodyterm.exe"; Tasks: foldermenu
Root: HKCU; Subkey: "Software\Classes\Directory\shell\BloodyTerm\command"; ValueType: string; ValueData: """{app}\bloodyterm.exe"" ""%1"""; Tasks: foldermenu
Root: HKCU; Subkey: "Software\Classes\Directory\Background\shell\BloodyTerm"; ValueType: string; ValueData: "{cm:OpenHere}"; Tasks: foldermenu; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\Directory\Background\shell\BloodyTerm"; ValueType: string; ValueName: "Icon"; ValueData: "{app}\bloodyterm.exe"; Tasks: foldermenu
Root: HKCU; Subkey: "Software\Classes\Directory\Background\shell\BloodyTerm\command"; ValueType: string; ValueData: """{app}\bloodyterm.exe"" ""%V"""; Tasks: foldermenu

[Run]
Filename: "{app}\bloodyterm.exe"; Description: "{cm:LaunchProgram,BloodyTerm}"; Flags: nowait postinstall skipifsilent

; The program runs this by itself to update: with /SILENT, and with /relaunch=PROGRAM to open again whether it went well or not.
[Code]
procedure DeinitializeSetup();
var
  Code: Integer;
begin
  if WizardSilent and (ExpandConstant('{param:relaunch}') <> '') then
    Exec(ExpandConstant('{param:relaunch}'), '', '', SW_SHOWNORMAL, ewNoWait, Code);
end;
