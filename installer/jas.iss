; Inno Setup script for JAS on Windows 11 (x64).
;
; Build (from the repo root, after `cargo leptos build --release` and staging
; dist\jas.exe, dist\target\site\, installer\stage\jas-service.exe and
; installer\stage\jas-launcher.exe):
;
;   iscc installer\jas.iss /DAppVersion=0.1.0
;
; Silent install:
;   JAS-Setup-0.1.0-x64.exe /VERYSILENT /PORT=8787 /LAN=0

#ifndef AppVersion
  #define AppVersion "0.1.0"
#endif
#ifndef DistDir
  #define DistDir "..\dist"
#endif
#define DefaultPort "8787"
#define ServiceName "JAS"

[Setup]
AppId={{DB8BE6A1-43CF-4D36-AB8D-930876410487}
AppName=JAS
AppVersion={#AppVersion}
AppVerName=JAS {#AppVersion}
AppPublisher=JAS community installer
AppPublisherURL=https://github.com/jkcoxson/jas
AppSupportURL=https://github.com/jkcoxson/jas/issues
DefaultDirName={autopf}\JAS
DefaultGroupName=JAS
DisableProgramGroupPage=yes
LicenseFile=license.txt
PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.19041
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
OutputDir=..\dist-installer
OutputBaseFilename=JAS-Setup-{#AppVersion}-x64
UninstallDisplayName=JAS (Jackson's App Sensei)
VersionInfoVersion={#AppVersion}.0
SetupLogging=yes

[Files]
Source: "{#DistDir}\jas.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#DistDir}\target\site\*"; DestDir: "{app}\site"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "stage\jas-service.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "stage\jas-launcher.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "jas-service.xml"; DestDir: "{app}"; Flags: ignoreversion
Source: "scripts\configure.ps1"; DestDir: "{app}\scripts"; Flags: ignoreversion
Source: "scripts\wait-for-port.ps1"; DestDir: "{app}\scripts"; Flags: ignoreversion
Source: "scripts\test-port.ps1"; DestDir: "{tmp}"; Flags: dontcopy

[Tasks]
Name: "desktopicon"; Description: "Create a &desktop shortcut that opens the JAS portal"; Flags: unchecked

[Icons]
Name: "{group}\JAS Portal"; Filename: "{app}\jas-launcher.exe"
Name: "{autodesktop}\JAS Portal"; Filename: "{app}\jas-launcher.exe"; Tasks: desktopicon
Name: "{group}\JAS data folder"; Filename: "{commonappdata}\JAS"
Name: "{group}\JAS logs"; Filename: "{commonappdata}\JAS\logs"
Name: "{group}\Uninstall JAS"; Filename: "{uninstallexe}"

[Registry]
Root: HKLM; Subkey: "Software\JAS"; ValueType: string; ValueName: "Port"; ValueData: "{code:GetPort}"; Flags: uninsdeletekey
Root: HKLM; Subkey: "Software\JAS"; ValueType: string; ValueName: "Lan"; ValueData: "{code:GetLan}"; Flags: uninsdeletekey
Root: HKLM; Subkey: "Software\JAS"; ValueType: string; ValueName: "InstallDir"; ValueData: "{app}"; Flags: uninsdeletekey

[Run]
Filename: "http://localhost:{code:GetPort}/"; Description: "Open the JAS portal"; Flags: postinstall shellexec skipifsilent

[UninstallRun]
Filename: "{sys}\net.exe"; Parameters: "stop {#ServiceName}"; RunOnceId: "StopService"; Flags: runhidden waituntilterminated
Filename: "{app}\jas-service.exe"; Parameters: "uninstall"; RunOnceId: "RemoveService"; Flags: runhidden waituntilterminated
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall delete rule name=""JAS Portal"""; RunOnceId: "RemoveFirewallPortal"; Flags: runhidden waituntilterminated
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall delete rule name=""JAS mDNS"""; RunOnceId: "RemoveFirewallMdns"; Flags: runhidden waituntilterminated

[UninstallDelete]
Type: filesandordirs; Name: "{app}"

[Code]
var
  PortPage: TWizardPage;
  PortEdit: TNewEdit;
  LanCheck: TNewCheckBox;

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
  Result := ExpandConstant('{commonappdata}\JAS');
end;

function ServiceInstalled: Boolean;
begin
  Result := RegKeyExists(HKLM, 'SYSTEM\CurrentControlSet\Services\{#ServiceName}');
end;

function PreviousValue(const ValueName, Fallback: String): String;
var
  S: String;
begin
  if RegQueryStringValue(HKLM, 'Software\JAS', ValueName, S) and (S <> '') then
    Result := S
  else
    Result := Fallback;
end;

function CurrentPort: Integer;
begin
  Result := StrToIntDef(Trim(PortEdit.Text), -1);
end;

function GetPort(Param: String): String;
begin
  Result := IntToStr(CurrentPort);
end;

function GetLan(Param: String): String;
begin
  if LanCheck.Checked then
    Result := '1'
  else
    Result := '0';
end;

function BindAddress: String;
begin
  if LanCheck.Checked then
    Result := '0.0.0.0'
  else
    Result := '127.0.0.1';
end;

procedure InitializeWizard;
var
  PortLabel, PortHint, LanHint: TNewStaticText;
  DefaultPortText, DefaultLan: String;
begin
  DefaultPortText := ExpandConstant('{param:PORT|' + PreviousValue('Port', '{#DefaultPort}') + '}');
  DefaultLan := ExpandConstant('{param:LAN|' + PreviousValue('Lan', '0') + '}');

  PortPage := CreateCustomPage(wpSelectDir, 'Portal settings',
    'Choose how you will open the JAS web portal.');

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
  PortEdit.Text := DefaultPortText;

  PortHint := TNewStaticText.Create(PortPage);
  PortHint.Parent := PortPage.Surface;
  PortHint.AutoSize := False;
  PortHint.WordWrap := True;
  PortHint.Left := 0;
  PortHint.Top := PortEdit.Top + PortEdit.Height + ScaleY(6);
  PortHint.Width := PortPage.SurfaceWidth;
  PortHint.Height := ScaleY(32);
  PortHint.Caption := 'JAS defaults to 8787 here. Setup checks that Windows lets it listen on ' +
    'the port before installing.';

  LanCheck := TNewCheckBox.Create(PortPage);
  LanCheck.Parent := PortPage.Surface;
  LanCheck.Left := 0;
  LanCheck.Top := PortHint.Top + PortHint.Height + ScaleY(16);
  LanCheck.Width := PortPage.SurfaceWidth;
  LanCheck.Caption := 'Allow other devices on my network to open the portal';
  LanCheck.Checked := (DefaultLan = '1');

  LanHint := TNewStaticText.Create(PortPage);
  LanHint.Parent := PortPage.Surface;
  LanHint.AutoSize := False;
  LanHint.WordWrap := True;
  LanHint.Left := ScaleX(18);
  LanHint.Top := LanCheck.Top + LanCheck.Height + ScaleY(4);
  LanHint.Width := PortPage.SurfaceWidth - ScaleX(18);
  LanHint.Height := ScaleY(64);
  LanHint.Caption := 'Leave this off to keep the portal reachable only from this PC ' +
    '(http://localhost). Turning it on listens on all interfaces and adds Windows Firewall ' +
    'rules for private and domain networks. The portal has no password, so only enable it on a ' +
    'network you trust. JAS reaches your iPhone by connecting out to it; this option is not needed for that.';
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Port: Integer;
  HadService: Boolean;
begin
  Result := '';
  Port := CurrentPort;
  if (Port < 1024) or (Port > 65535) then
  begin
    Result := 'The port must be a number between 1024 and 65535. Go back and change it.';
    Exit;
  end;

  // Stop an existing install first so its own listener does not block the port test.
  HadService := ServiceInstalled;
  if HadService then
    RunHidden(ExpandConstant('{sys}\net.exe'), 'stop {#ServiceName}');

  ExtractTemporaryFile('test-port.ps1');
  if RunScript(ExpandConstant('{tmp}\test-port.ps1'),
       '-Port ' + IntToStr(Port) + ' -BindAddress ' + BindAddress) <> 0 then
  begin
    if HadService then
      RunHidden(ExpandConstant('{sys}\net.exe'), 'start {#ServiceName}');
    Result := Format('Windows will not let JAS listen on port %d. It is either in use by another ' +
      'program or reserved by Windows. Go back and choose a different port (for example 8788).', [Port]);
    Exit;
  end;

  // Remove the old service registration so the new definition is installed cleanly.
  if HadService and FileExists(ExpandConstant('{app}\jas-service.exe')) then
    RunHidden(ExpandConstant('{app}\jas-service.exe'), 'uninstall');
end;

function UpdateReadyMemo(Space, NewLine, MemoUserInfoInfo, MemoDirInfo, MemoTypeInfo,
  MemoComponentsInfo, MemoGroupInfo, MemoTasksInfo: String): String;
var
  Access: String;
begin
  if LanCheck.Checked then
    Access := 'Any device on your network (firewall rules added)'
  else
    Access := 'This PC only';
  Result := MemoDirInfo + NewLine + NewLine +
    'Portal:' + NewLine +
    Space + 'Address: http://localhost:' + IntToStr(CurrentPort) + '/' + NewLine +
    Space + 'Reachable from: ' + Access + NewLine + NewLine +
    'Data folder:' + NewLine +
    Space + DataDir + NewLine + NewLine +
    'JAS will be installed as a Windows service that starts automatically.';
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  Port: String;
  Failed: Boolean;
  AppDir: String;
begin
  if CurStep <> ssPostInstall then
    Exit;

  Port := IntToStr(CurrentPort);
  AppDir := ExpandConstant('{app}');
  Failed := False;

  if RunScript(AppDir + '\scripts\configure.ps1',
       '-Port ' + Port + ' -AllowLan ' + GetLan('') + ' -DataDir "' + DataDir + '"') <> 0 then
  begin
    SuppressibleMsgBox('Setup could not write the JAS configuration in ' + DataDir +
      '. The service was not started.', mbError, MB_OK, IDOK);
    Exit;
  end;

  // Firewall rules are only needed when the portal listens beyond this PC.
  RunHidden(ExpandConstant('{sys}\netsh.exe'), 'advfirewall firewall delete rule name="JAS Portal"');
  RunHidden(ExpandConstant('{sys}\netsh.exe'), 'advfirewall firewall delete rule name="JAS mDNS"');
  if LanCheck.Checked then
  begin
    RunHidden(ExpandConstant('{sys}\netsh.exe'),
      'advfirewall firewall add rule name="JAS Portal" dir=in action=allow protocol=TCP localport=' +
      Port + ' profile=private,domain program="' + AppDir + '\jas.exe"');
    RunHidden(ExpandConstant('{sys}\netsh.exe'),
      'advfirewall firewall add rule name="JAS mDNS" dir=in action=allow protocol=UDP ' +
      'profile=private,domain program="' + AppDir + '\jas.exe"');
  end;

  if RunHidden(AppDir + '\jas-service.exe', 'install') <> 0 then
    Failed := True;
  if (not Failed) and (RunHidden(AppDir + '\jas-service.exe', 'start') <> 0) then
    Failed := True;

  if (not Failed) and
     (RunScript(AppDir + '\scripts\wait-for-port.ps1', '-Port ' + Port + ' -TimeoutSec 30') <> 0) then
    Failed := True;

  if Failed then
    SuppressibleMsgBox('JAS was installed, but the service did not start listening on port ' + Port +
      '.' + #13#10 + #13#10 + 'Check the logs in ' + DataDir + '\logs, or reinstall and pick a different port.',
      mbError, MB_OK, IDOK);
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
        DelTree(DataDir, True, True, True);
    end;
  end;
end;
