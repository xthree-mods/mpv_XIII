; Copyright (c) 2026 taitoz
; SPDX-License-Identifier: GPL-3.0-or-later
;
; Inno Setup script for the mpv portable configuration.
; The installer bundles ONLY our own config/scripts/shaders and mpv-forward.exe.
; It never downloads or bundles third-party binaries: mpv/ffmpeg/ffprobe are
; detected in the selected folder and on PATH, with manual locate + re-check.
;
; Build:
;   powershell -File installer\stage.ps1
;   "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" /DAppVersion=0.1.0 installer\setup.iss

#ifndef AppVersion
  #define AppVersion "0.1.0"
#endif

[Setup]
AppId={{8F2E7C1A-4B3D-4E5F-9A6C-1D2E3F4A5B6C}}
AppName=mpv portable config
AppVersion={#AppVersion}
AppVerName=mpv portable config {#AppVersion}
AppPublisher=xthree-mods
AppPublisherURL=https://github.com/xthree-mods/mpv_XIII
AppSupportURL=https://github.com/xthree-mods/mpv_XIII/issues
DefaultDirName={localappdata}\Programs\mpv
UsePreviousAppDir=yes
PrivilegesRequired=lowest
OutputDir=output
OutputBaseFilename=mpv-portable-config-{#AppVersion}-setup
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern
DisableProgramGroupPage=yes
ChangesEnvironment=yes
LicenseFile=..\LICENSE
UninstallDisplayName=mpv portable config

[Messages]
SelectDirDesc=Where is your mpv player folder?
SelectDirLabel3=Setup will install "portable_config" and mpv-forward.exe into the folder that contains (or will contain) mpv.exe.%n%nIf mpv is not installed yet, choose the folder where you plan to place it.

[Files]
Source: "stage\payload\*"; DestDir: "{app}\portable_config"; Flags: recursesubdirs createallsubdirs ignoreversion
Source: "stage\mpv-forward.exe"; DestDir: "{app}"; Flags: ignoreversion

[Tasks]
Name: "assoc"; Description: "Register mpv-forward in ""Open with"" for video types (per-user)"; GroupDescription: "File associations:"
Name: "assocforce"; Description: "Also claim default-video-player status (downloads SetUserFTA helper once)"; GroupDescription: "File associations:"; Flags: unchecked
Name: "path"; Description: "Add the player folder to the user PATH (HKCU only; Machine PATH is never changed)"; GroupDescription: "Integration:"; Flags: unchecked
Name: "launch"; Description: "Launch mpv"; GroupDescription: "After installation:"; Flags: unchecked

[Code]
const
  RegKey = 'Software\taitoz\mpv-portable-config';
  UrlMpv = 'https://mpv.io/installation/';
  UrlFfmpeg = 'https://www.gyan.dev/ffmpeg/builds/';

var
  DepsPage: TWizardPage;
  LblMpv, LblFfprobe, LblFfmpeg, LblSummary: TNewStaticText;
  EdtMpv: TNewEdit;
  MpvExePath, FfprobePath, FfmpegPath, BackupDir: String;
  WarnedOptional, ManualPathBad: Boolean;

function FindOnPath(const ExeName: String): String;
var
  PathEnv, Dir: String;
  P: Integer;
begin
  Result := '';
  PathEnv := GetEnv('PATH');
  while PathEnv <> '' do
  begin
    P := Pos(';', PathEnv);
    if P = 0 then
    begin
      Dir := PathEnv;
      PathEnv := '';
    end
    else
    begin
      Dir := Copy(PathEnv, 1, P - 1);
      PathEnv := Copy(PathEnv, P + 1, Length(PathEnv));
    end;
    Dir := Trim(Dir);
    if (Dir <> '') and FileExists(AddBackslash(RemoveBackslash(Dir)) + ExeName) then
    begin
      Result := AddBackslash(RemoveBackslash(Dir)) + ExeName;
      exit;
    end;
  end;
end;

function FindExe(const Dir, ExeName: String): String;
begin
  if FileExists(AddBackslash(Dir) + ExeName) then
    Result := AddBackslash(Dir) + ExeName
  else
    Result := FindOnPath(ExeName);
end;

function DepLine(const ExeName, Path: String): String;
var Ver: String;
begin
  if Path = '' then
    Result := ExeName + '        NOT FOUND'
  else
  begin
    if GetVersionNumbersString(Path, Ver) and (Ver <> '') then
      Result := ExeName + '        ' + Path + '  (v' + Ver + ')'
    else
      Result := ExeName + '        ' + Path;
  end;
end;

procedure UpdateDepLabels();
begin
  LblMpv.Caption := DepLine('mpv.exe   ', MpvExePath);
  if MpvExePath = '' then
    LblMpv.Caption := LblMpv.Caption + '   (required)';
  LblFfprobe.Caption := DepLine('ffprobe.exe', FfprobePath);
  LblFfmpeg.Caption := DepLine('ffmpeg.exe ', FfmpegPath);
  if ManualPathBad then
    LblSummary.Caption := 'The mpv.exe path entered above does not exist — fix it or clear the field for auto-detection.'
  else if MpvExePath = '' then
    LblSummary.Caption := 'mpv.exe is required. Install a build into the chosen folder or enter its path below.'
  else if (FfprobePath = '') or (FfmpegPath = '') then
    LblSummary.Caption := 'Optional tools missing: Ctrl+i metadata copy needs ffprobe; ffmpeg is used by external tooling. Playback itself is unaffected.'
  else
    LblSummary.Caption := 'All dependencies found.';
end;

procedure RecheckDeps(Sender: TObject);
var Dir, Manual: String;
begin
  Dir := WizardDirValue;
  Manual := Trim(EdtMpv.Text);
  ManualPathBad := (Manual <> '') and (not FileExists(Manual));
  if (Manual <> '') and (not ManualPathBad) then
  begin
    MpvExePath := Manual;
    if Lowercase(RemoveBackslash(ExtractFileDir(Manual))) <> Lowercase(RemoveBackslash(Dir)) then
      WizardForm.DirEdit.Text := ExtractFileDir(Manual);
  end
  else
    MpvExePath := FindExe(Dir, 'mpv.exe');
  FfprobePath := FindExe(Dir, 'ffprobe.exe');
  FfmpegPath := FindExe(Dir, 'ffmpeg.exe');
  UpdateDepLabels;
end;

procedure BrowseMpv(Sender: TObject);
var F: String;
begin
  if GetOpenFileName('Locate mpv.exe', F, '', 'mpv executable|mpv.exe|All files|*.*', '.exe') then
  begin
    EdtMpv.Text := F;
    RecheckDeps(nil);
  end;
end;

procedure OnLinkClick(Sender: TObject; const Link: String; LinkType: TSysLinkType);
var Code: Integer;
begin
  if LinkType = sltURL then
    ShellExec('open', Link, '', '', SW_SHOW, ewNoWait, Code);
end;

procedure PlaceLabel(Lbl: TNewStaticText; T, W, H: Integer);
begin
  Lbl.Top := T;
  Lbl.Left := 0;
  Lbl.Width := W;
  Lbl.Height := H;
end;

procedure PlaceButton(Btn: TNewButton; L, T, W: Integer);
begin
  Btn.Left := L;
  Btn.Top := T;
  Btn.Width := W;
  Btn.Height := 23;
end;

procedure InitializeWizard();
var
  LblHead, LblPath: TNewStaticText;
  BtnRecheck, BtnBrowse: TNewButton;
  LnkMpv, LnkFfmpeg: TNewLinkLabel;
  SW: Integer;
begin
  DepsPage := CreateCustomPage(wpSelectDir, 'Dependency check',
    'mpv / ffprobe / ffmpeg detection');
  SW := DepsPage.SurfaceWidth;

  LblHead := TNewStaticText.Create(DepsPage);
  LblHead.Parent := DepsPage.Surface;
  PlaceLabel(LblHead, 0, SW, 30);
  LblHead.WordWrap := True;
  LblHead.Caption := 'This installer does not download or bundle mpv, ffmpeg or ffprobe. The selected folder and PATH were checked:';

  LblMpv := TNewStaticText.Create(DepsPage);
  LblMpv.Parent := DepsPage.Surface;
  PlaceLabel(LblMpv, 34, SW, 16);

  LblFfprobe := TNewStaticText.Create(DepsPage);
  LblFfprobe.Parent := DepsPage.Surface;
  PlaceLabel(LblFfprobe, 52, SW, 16);

  LblFfmpeg := TNewStaticText.Create(DepsPage);
  LblFfmpeg.Parent := DepsPage.Surface;
  PlaceLabel(LblFfmpeg, 70, SW, 16);

  LblSummary := TNewStaticText.Create(DepsPage);
  LblSummary.Parent := DepsPage.Surface;
  PlaceLabel(LblSummary, 92, SW, 30);
  LblSummary.WordWrap := True;

  LblPath := TNewStaticText.Create(DepsPage);
  LblPath.Parent := DepsPage.Surface;
  PlaceLabel(LblPath, 126, SW, 14);
  LblPath.Caption := 'mpv.exe path (optional — overrides detection):';

  EdtMpv := TNewEdit.Create(DepsPage);
  EdtMpv.Parent := DepsPage.Surface;
  EdtMpv.Left := 0;
  EdtMpv.Top := 142;
  EdtMpv.Width := SW - 42;

  BtnBrowse := TNewButton.Create(DepsPage);
  BtnBrowse.Parent := DepsPage.Surface;
  BtnBrowse.Left := SW - 36;
  BtnBrowse.Top := 141;
  BtnBrowse.Width := 36;
  BtnBrowse.Height := 24;
  BtnBrowse.Caption := '...';
  BtnBrowse.OnClick := @BrowseMpv;

  BtnRecheck := TNewButton.Create(DepsPage);
  BtnRecheck.Parent := DepsPage.Surface;
  PlaceButton(BtnRecheck, 0, 174, 110);
  BtnRecheck.Caption := 'Re-check';
  BtnRecheck.OnClick := @RecheckDeps;

  LnkMpv := TNewLinkLabel.Create(DepsPage);
  LnkMpv.Parent := DepsPage.Surface;
  LnkMpv.Left := 120;
  LnkMpv.Top := 176;
  LnkMpv.Width := SW - 120;
  LnkMpv.Height := 16;
  LnkMpv.Caption := 'mpv builds: <a href="' + UrlMpv + '">' + UrlMpv + '</a>';
  LnkMpv.OnLinkClick := @OnLinkClick;

  LnkFfmpeg := TNewLinkLabel.Create(DepsPage);
  LnkFfmpeg.Parent := DepsPage.Surface;
  LnkFfmpeg.Left := 120;
  LnkFfmpeg.Top := 194;
  LnkFfmpeg.Width := SW - 120;
  LnkFfmpeg.Height := 16;
  LnkFfmpeg.Caption := 'ffmpeg + ffprobe: <a href="' + UrlFfmpeg + '">' + UrlFfmpeg + '</a>';
  LnkFfmpeg.OnLinkClick := @OnLinkClick;
end;

function NextButtonClick(CurPageID: Integer): Boolean;
begin
  Result := True;
  if CurPageID = wpSelectDir then
    RecheckDeps(nil)
  else if CurPageID = DepsPage.ID then
  begin
    if MpvExePath = '' then
    begin
      MsgBox('mpv.exe was not found in the selected folder or on PATH.' + #13#10 +
             'Install an mpv build first, or enter its full path in the mpv.exe field.',
             mbError, MB_OK);
      Result := False;
    end
    else if ((FfprobePath = '') or (FfmpegPath = '')) and (not WarnedOptional) then
    begin
      WarnedOptional := True;
      Result := MsgBox('ffprobe.exe and/or ffmpeg.exe were not found.' + #13#10 +
                       'The config will work for playback, but Ctrl+i metadata copy (ffprobe) will be unavailable.' + #13#10#13#10 +
                       'Continue with a playback-only install?',
                       mbConfirmation, MB_YESNO) = IDYES;
    end;
  end
  else if CurPageID = wpReady then
  begin
    if DirExists(ExpandConstant('{app}\portable_config')) then
    begin
      BackupDir := ExpandConstant('{app}\portable_config.backup-' +
                   GetDateTimeString('yyyymmdd-hhnnss', '-', ':'));
      if not RenameFile(ExpandConstant('{app}\portable_config'), BackupDir) then
      begin
        MsgBox('Could not rename the existing portable_config folder.' + #13#10 +
               'Close any programs or terminals that have it open and try again.',
               mbError, MB_OK);
        Result := False;
      end
      else
        Log('Backed up existing portable_config to ' + BackupDir);
    end;
  end;
end;

function PathContains(const PathEnv, Dir: String): Boolean;
var
  S, D, Entry: String;
  P: Integer;
begin
  Result := False;
  S := PathEnv;
  D := Lowercase(RemoveBackslash(Trim(Dir)));
  while S <> '' do
  begin
    P := Pos(';', S);
    if P = 0 then
    begin
      Entry := S;
      S := '';
    end
    else
    begin
      Entry := Copy(S, 1, P - 1);
      S := Copy(S, P + 1, Length(S));
    end;
    if Lowercase(RemoveBackslash(Trim(Entry))) = D then
    begin
      Result := True;
      exit;
    end;
  end;
end;

procedure AddToUserPath();
var
  Dir, OldPath, NewPath: String;
begin
  Dir := RemoveBackslash(ExpandConstant('{app}'));
  if not RegQueryStringValue(HKCU, 'Environment', 'Path', OldPath) then
    OldPath := '';
  if PathContains(OldPath, Dir) then
    exit;
  NewPath := OldPath;
  if (NewPath <> '') and (NewPath[Length(NewPath)] <> ';') then
    NewPath := NewPath + ';';
  NewPath := NewPath + Dir;
  if RegWriteExpandStringValue(HKCU, 'Environment', 'Path', NewPath) then
    RegWriteStringValue(HKCU, RegKey, 'AddedToPath', Dir)
  else
    MsgBox('Could not update the user PATH.', mbError, MB_OK);
end;

procedure RunRegistration();
var
  Params, Shell: String;
  Code: Integer;
begin
  Shell := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  Params := '-NoProfile -ExecutionPolicy Bypass -File "' +
            ExpandConstant('{app}\portable_config\tools\mpv-forward\Register-MpvForward.ps1') +
            '" -NoSettingsPrompt';
  if not WizardIsTaskSelected('assocforce') then
    Params := Params + ' -NoForce';
  if (not Exec(Shell, Params, '', SW_HIDE, ewWaitUntilTerminated, Code)) or (Code <> 0) then
    MsgBox('File association script failed (exit code ' + IntToStr(Code) + ').' + #13#10 +
           'You can re-run it later: portable_config\tools\mpv-forward\Register-MpvForward.ps1',
           mbError, MB_OK);
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  Code: Integer;
begin
  if CurStep = ssPostInstall then
  begin
    if WizardIsTaskSelected('path') then
      AddToUserPath;
    if WizardIsTaskSelected('assoc') or WizardIsTaskSelected('assocforce') then
      RunRegistration;
    if WizardIsTaskSelected('launch') and (MpvExePath <> '') then
      ShellExec('open', MpvExePath, '', '', SW_SHOWNORMAL, ewNoWait, Code);
  end;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  Added, OldPath, NewPath, Entry, Dir: String;
  P: Integer;
begin
  if CurUninstallStep = usPostUninstall then
  begin
    if RegQueryStringValue(HKCU, RegKey, 'AddedToPath', Added) and (Added <> '') then
    begin
      if RegQueryStringValue(HKCU, 'Environment', 'Path', OldPath) then
      begin
        Dir := Lowercase(RemoveBackslash(Trim(Added)));
        NewPath := '';
        while OldPath <> '' do
        begin
          P := Pos(';', OldPath);
          if P = 0 then
          begin
            Entry := OldPath;
            OldPath := '';
          end
          else
          begin
            Entry := Copy(OldPath, 1, P - 1);
            OldPath := Copy(OldPath, P + 1, Length(OldPath));
          end;
          if Lowercase(RemoveBackslash(Trim(Entry))) <> Dir then
          begin
            if NewPath <> '' then
              NewPath := NewPath + ';';
            NewPath := NewPath + Entry;
          end;
        end;
        RegWriteExpandStringValue(HKCU, 'Environment', 'Path', NewPath);
      end;
    end;
    RegDeleteKeyIncludingSubkeys(HKCU, RegKey);
  end;
end;
