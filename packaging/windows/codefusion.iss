; Inno Setup script for the CodeFusion Windows installer.
; Built by tool/release_windows.ps1, which passes the version and the
; folders; see docs/PACKAGING.md. To build by hand:
;
;   ISCC.exe /DAppVersion=0.1.0 /DSourceDir=<release folder> ^
;            /DOutputDir=<output folder> packaging\windows\codefusion.iss
;
; The installer is per-user (no administrator prompt): it installs to
; %LOCALAPPDATA%\Programs\CodeFusion, the same place VS Code and other
; developer tools use. The user's data in %USERPROFILE%\.codefusion is never
; touched, by an update or by uninstalling.

#ifndef AppVersion
  #error AppVersion is not defined (pass /DAppVersion=x.y.z)
#endif
#ifndef SourceDir
  #error SourceDir is not defined (pass /DSourceDir=<flutter release folder>)
#endif
#ifndef OutputDir
  #define OutputDir "."
#endif

#define AppName "CodeFusion"
#define AppExe "codefusion.exe"
#define HostExe "codefusion_host.exe"

[Setup]
; Never change AppId: Windows uses it to recognize an update of the
; installed app (and to uninstall it).
AppId={{9A7106D6-6995-45B1-AB34-21B84228391E}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher=Kevin Moore
AppPublisherURL=https://github.com/kevindmoore/codefusion
AppSupportURL=https://github.com/kevindmoore/codefusion/issues
AppUpdatesURL=https://github.com/kevindmoore/codefusion/releases
VersionInfoVersion={#AppVersion}
VersionInfoProductName={#AppName}
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
; x64 build; Windows on ARM runs it through its x64 emulation.
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763
OutputDir={#OutputDir}
OutputBaseFilename=CodeFusion-{#AppVersion}-Setup
SetupIconFile=..\..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#AppExe}
UninstallDisplayName={#AppName}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
; Restart Manager closes the app before files are replaced; the Host has
; no window, so it is stopped in PrepareToInstall below.
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
; The Flutter app (codefusion.exe, its DLLs and data\) and the bundled Host
; (CodeFusionHost\bin\codefusion_host.exe, CodeFusionHost\lib\sqlite3.dll).
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[InstallDelete]
; Files a previous version had and this one doesn't would otherwise stay.
Type: filesandordirs; Name: "{app}\data"
Type: filesandordirs; Name: "{app}\CodeFusionHost"

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExe}"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent

[Code]
{ Stops the bundled Host this installation started, so its files can be
  replaced or removed. Only the Host inside this install folder is
  stopped (matched by its full path), never a development Host run with
  `dart run`. The app starts it again the next time it opens. }
procedure StopBundledHost();
var
  HostPath, Command: String;
  ResultCode: Integer;
begin
  HostPath := ExpandConstant('{app}\CodeFusionHost\bin\{#HostExe}');
  if not FileExists(HostPath) then Exit;
  { Quoted for PowerShell: a ' in the path (C:\Users\O'Brien) doubles. }
  StringChangeEx(HostPath, '''', '''''', True);
  Command :=
    '-NoProfile -NonInteractive -Command "' +
    'Get-CimInstance Win32_Process -Filter ''Name = ''''{#HostExe}'''''' | ' +
    'Where-Object { $_.ExecutablePath -eq ''' + HostPath + ''' } | ' +
    'ForEach-Object { Stop-Process -Id $_.ProcessId -Force }"';
  Exec('powershell.exe', Command, '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  StopBundledHost();
  Result := '';
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usUninstall then StopBundledHost();
end;
