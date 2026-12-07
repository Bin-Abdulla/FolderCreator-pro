#define AppName "Folder Creator"
#ifndef AppVersion
  #define AppVersion "2.0.0"
#endif

[Setup]
AppId={{8F3C2A51-6B7D-4E2A-9C1F-FC0D3A7B2E10}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher=Ahmed Abdulla
DefaultDirName={autopf}\Folder Creator
DisableProgramGroupPage=yes
DisableDirPage=auto
OutputDir=..\output
OutputBaseFilename=FolderCreator_Setup
SetupIconFile=..\assets\icon.ico
UninstallDisplayIcon={app}\FolderCreator.exe
UninstallDisplayName={#AppName}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
CloseApplications=no

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; GroupDescription: "Shortcuts:"

[Files]
Source: "..\dist\FolderCreator.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "cleanup-old.ps1"; Flags: dontcopy

[Icons]
Name: "{autoprograms}\Folder Creator"; Filename: "{app}\FolderCreator.exe"
Name: "{autodesktop}\Folder Creator"; Filename: "{app}\FolderCreator.exe"; Tasks: desktopicon

[Run]
; Runs as the signed-in user (not the admin account), so startup and the
; right-click menu get registered for the person who will use it.
Filename: "{app}\FolderCreator.exe"; Description: "Start Folder Creator now"; Flags: nowait postinstall

[UninstallRun]
Filename: "{sys}\taskkill.exe"; Parameters: "/f /im FolderCreator.exe"; Flags: runhidden waituntilterminated; RunOnceId: "StopApp"
Filename: "{app}\FolderCreator.exe"; Parameters: "/uninstall"; Flags: runhidden waituntilterminated; RunOnceId: "CleanRegistry"

[Code]
// Before installing: close a running copy, then remove every trace of the
// OLD Folder Creator (Python / AutoHotkey versions and their files).
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  ResultCode: Integer;
begin
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/f /im FolderCreator.exe', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  ExtractTemporaryFile('cleanup-old.ps1');
  Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
       '-NoProfile -ExecutionPolicy Bypass -File "' + ExpandConstant('{tmp}\cleanup-old.ps1') + '" -Silent',
       '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Sleep(300);
  Result := '';
end;
