; Inno Setup script for JAS on Windows 11 (x64), per-user install.
;
; Everything lives under %LOCALAPPDATA%\Programs\JAS without administrator
; rights. Data, config, and logs live in {app}\data. JAS runs as the signed-in
; user, started by jas-launcher.exe (optionally at every sign-in) with a
; system tray icon to open the portal or stop the server.
;
; Build (from the repo root, after `cargo leptos build --release` and staging
; dist\jas.exe, dist\target\site\ and installer\stage\jas-launcher.exe):
;
;   iscc installer\jas.iss /DAppVersion=0.1.0
;
; Silent install:
;   JAS-installer-x86_64.exe /VERYSILENT /PORT=8787

#ifndef AppVersion
  #define AppVersion "0.1.0"
#endif
#ifndef DistDir
  #define DistDir "..\dist"
#endif
#define DefaultPort "8787"

[Setup]
AppId={{DB8BE6A1-43CF-4D36-AB8D-930876410487}
AppName=JAS
AppVersion={#AppVersion}
AppVerName=JAS {#AppVersion}
AppPublisher=JAS community installer
AppPublisherURL=https://github.com/jkcoxson/jas
AppSupportURL=https://github.com/jkcoxson/jas/issues
; With PrivilegesRequired=lowest, {autopf} is %LOCALAPPDATA%\Programs.
DefaultDirName={autopf}\JAS
DisableProgramGroupPage=yes
LicenseFile=license.txt
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.19041
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
OutputDir=..\dist-installer
OutputBaseFilename=JAS-installer-x86_64
UninstallDisplayName=JAS (Jackson's App Sensei)
UninstallDisplayIcon={app}\jas.ico
VersionInfoVersion={#AppVersion}.0
SetupLogging=yes

[Tasks]
Name: "autostart"; Description: "Start JAS automatically when I sign in to Windows"
Name: "desktopicon"; Description: "Create a &desktop shortcut that opens the JAS portal"; Flags: unchecked

[Files]
Source: "{#DistDir}\jas.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#DistDir}\target\site\*"; DestDir: "{app}\site"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "stage\jas-launcher.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\public\favicon.ico"; DestDir: "{app}"; DestName: "jas.ico"; Flags: ignoreversion
Source: "scripts\configure.ps1"; DestDir: "{app}\scripts"; Flags: ignoreversion
Source: "scripts\stop-jas.ps1"; DestDir: "{app}\scripts"; Flags: ignoreversion
Source: "scripts\test-port.ps1"; DestDir: "{tmp}"; Flags: dontcopy

[Icons]
Name: "{autoprograms}\JAS"; Filename: "{app}\jas-launcher.exe"; IconFilename: "{app}\jas.ico"
Name: "{autodesktop}\JAS"; Filename: "{app}\jas-launcher.exe"; IconFilename: "{app}\jas.ico"; Tasks: desktopicon

[Registry]
Root: HKCU; Subkey: "Software\JAS"; ValueType: string; ValueName: "Port"; ValueData: "{code:GetPort}"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "JAS"; ValueData: """{app}\jas-launcher.exe"" --background"; Flags: uninsdeletevalue; Tasks: autostart

[Run]
Filename: "{app}\jas-launcher.exe"; Description: "Open the JAS portal"; Flags: postinstall nowait skipifsilent

[UninstallRun]
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File ""{app}\scripts\stop-jas.ps1"" -InstallDir ""{app}"""; RunOnceId: "StopJas"; Flags: runhidden waituntilterminated

[UninstallDelete]
Type: files; Name: "{app}\jas.exe"
Type: filesandordirs; Name: "{app}\site"
Type: files; Name: "{app}\jas-launcher.exe"
Type: files; Name: "{app}\jas.ico"
Type: filesandordirs; Name: "{app}\scripts"

[Code]
var
  PortPage: TWizardPage;
  PortEdit: TNewEdit;

function PowerShellExe: String;
begin
  Result := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
end;

function RunHidden(const FileName, Params: String): Integer;
var
  Code: Integer;
begin
  if not Exec(FileName, Params, '', SW_HIDE, ewWaitUntilTerminated, Code) then
    Code := -1;
  Log(Format('Run: %s %s -> %d', [FileName, Params, Code]));
  Result := Code;
end;

function RunScript(const ScriptPath, Args: String): Integer;
begin
  Result := RunHidden(PowerShellExe,
    '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + ScriptPath + '" ' + Args);
end;

function DataDir: String;
begin
  Result := ExpandConstant('{app}\data');
end;

function PreviousPort: String;
var
  S: String;
begin
  if RegQueryStringValue(HKCU, 'Software\JAS', 'Port', S) and (S <> '') then
    Result := S
  else
    Result := '{#DefaultPort}';
end;

function CurrentPort: Integer;
begin
  Result := StrToIntDef(Trim(PortEdit.Text), -1);
end;

function GetPort(Param: String): String;
begin
  Result := IntToStr(CurrentPort);
end;

procedure InitializeWizard;
var
  PortLabel, PortHint: TNewStaticText;
begin
  PortPage := CreateCustomPage(wpSelectDir, 'Portal settings',
    'Choose the port for the JAS web portal.');

  PortLabel := TNewStaticText.Create(PortPage);
  PortLabel.Parent := PortPage.Surface;
  PortLabel.Caption := 'Port number:';
  PortLabel.Left := 0;
  PortLabel.Top := 0;

  PortEdit := TNewEdit.Create(PortPage);
  PortEdit.Parent := PortPage.Surface;
  PortEdit.Left := 0;
  PortEdit.Top := PortLabel.Top + PortLabel.Height + ScaleY(4);
  PortEdit.Width := ScaleX(80);
  PortEdit.Text := ExpandConstant('{param:PORT|' + PreviousPort + '}');

  PortHint := TNewStaticText.Create(PortPage);
  PortHint.Parent := PortPage.Surface;
  PortHint.AutoSize := False;
  PortHint.WordWrap := True;
  PortHint.Left := 0;
  PortHint.Top := PortEdit.Top + PortEdit.Height + ScaleY(8);
  PortHint.Width := PortPage.SurfaceWidth;
  PortHint.Height := ScaleY(96);
  PortHint.Caption := 'JAS defaults to 8787. Setup checks that Windows lets it listen on the port ' +
    'before installing.' + #13#10 + #13#10 +
    'The portal is reachable only from this PC (http://127.0.0.1:<port>/) and has no password. ' +
    'JAS reaches your iPhone by connecting out to it. To open the portal to other devices later, ' +
    'edit "bind" in ' + DataDir + '\jas.toml.';
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Port: Integer;
  StopScript: String;
begin
  Result := '';
  Port := CurrentPort;
  if (Port < 1024) or (Port > 65535) then
  begin
    Result := 'The port must be a number between 1024 and 65535. Go back and change it.';
    Exit;
  end;

  // Stop a running JAS from a previous install so its files can be replaced
  // and its own listener does not block the port test.
  StopScript := ExpandConstant('{app}\scripts\stop-jas.ps1');
  if FileExists(StopScript) then
    RunScript(StopScript, '-InstallDir "' + ExpandConstant('{app}') + '"');

  ExtractTemporaryFile('test-port.ps1');
  if RunScript(ExpandConstant('{tmp}\test-port.ps1'),
       '-Port ' + IntToStr(Port) + ' -BindAddress 127.0.0.1') <> 0 then
  begin
    Result := Format('Windows will not let JAS listen on port %d. It is either in use by another ' +
      'program or reserved by Windows. Go back and choose a different port (for example 8788).', [Port]);
  end;
end;

function UpdateReadyMemo(Space, NewLine, MemoUserInfoInfo, MemoDirInfo, MemoTypeInfo,
  MemoComponentsInfo, MemoGroupInfo, MemoTasksInfo: String): String;
begin
  Result := MemoDirInfo + NewLine + NewLine +
    'Portal:' + NewLine +
    Space + 'http://127.0.0.1:' + IntToStr(CurrentPort) + '/ (this PC only)' + NewLine + NewLine +
    'Data folder:' + NewLine +
    Space + DataDir;
  if MemoTasksInfo <> '' then
    Result := Result + NewLine + NewLine + MemoTasksInfo;
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  AppDir: String;
begin
  if CurStep <> ssPostInstall then
    Exit;

  AppDir := ExpandConstant('{app}');

  if RunScript(AppDir + '\scripts\configure.ps1',
       '-Port ' + IntToStr(CurrentPort) + ' -DataDir "' + DataDir + '"') <> 0 then
  begin
    SuppressibleMsgBox('Setup could not write the JAS configuration in ' + DataDir +
      '. JAS was not started.', mbError, MB_OK, IDOK);
    Exit;
  end;

  // An upgrade where "start at sign-in" was switched off must drop the old entry.
  if not WizardIsTaskSelected('autostart') then
    RegDeleteValue(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Run', 'JAS');

  // Start JAS now. The launcher waits until the port answers (up to 30 s) and
  // spawns the detached tray icon before exiting.
  if RunHidden(AppDir + '\jas-launcher.exe', '--background --quiet') <> 0 then
    SuppressibleMsgBox('JAS was installed, but it did not start listening on port ' +
      IntToStr(CurrentPort) + '.' + #13#10 + #13#10 + 'Check the log at ' + DataDir +
      '\logs\jas.log, or reinstall and pick a different port.', mbError, MB_OK, IDOK);
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usPostUninstall then
  begin
    if DirExists(DataDir) and (not UninstallSilent) then
    begin
      if MsgBox('Also delete your JAS data (database, stored IPAs, settings and encryption key) in ' +
           DataDir + '?' + #13#10 + #13#10 +
           'Choose No to keep it for a future reinstall.',
           mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES then
      begin
        DelTree(DataDir, True, True, True);
        RemoveDir(ExpandConstant('{app}'));
      end;
    end;
  end;
end;
