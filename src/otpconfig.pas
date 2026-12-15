{ Connection settings: where they are kept and the dialog that edits them.

  The settings live in connection.ini, in the user's configuration folder
  (~/.config/aviation-otp-desktop on Linux, %LOCALAPPDATA%\aviation-otp-desktop
  on Windows). The password is written there only when the user ticks
  "Lembrar a senha"; otherwise the dialog asks for it at every start. }
unit otpconfig;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, ExtCtrls, Spin, Dialogs, IniFiles,
  otpdata;

function SettingsFile: string;
function LoadSettings(out ARememberPassword: Boolean): TConnectionSettings;
procedure SaveSettings(const ASettings: TConnectionSettings; ARememberPassword: Boolean);

{ Shows the connection dialog. Returns False when the user cancels. }
function EditSettings(var ASettings: TConnectionSettings; var ARememberPassword: Boolean;
  const AMessage: string): Boolean;

implementation

const
  SECTION = 'oracle';

function SettingsFile: string;
begin
  Result := IncludeTrailingPathDelimiter(GetAppConfigDir(False)) + 'connection.ini';
end;

function LoadSettings(out ARememberPassword: Boolean): TConnectionSettings;
var
  Ini: TIniFile;
begin
  // Defaults: the observatory running on this machine (python tasks.py up)
  Ini := TIniFile.Create(SettingsFile);
  try
    Result.Host := Ini.ReadString(SECTION, 'host', 'localhost');
    Result.Port := Ini.ReadInteger(SECTION, 'port', 1521);
    Result.Service := Ini.ReadString(SECTION, 'service', 'FREEPDB1');
    Result.User := Ini.ReadString(SECTION, 'user', 'OTP');
    Result.Password := Ini.ReadString(SECTION, 'password', '');
    Result.ClientFolder := Ini.ReadString(SECTION, 'client_folder', '');
    ARememberPassword := Result.Password <> '';
  finally
    Ini.Free;
  end;
end;

procedure SaveSettings(const ASettings: TConnectionSettings; ARememberPassword: Boolean);
var
  Ini: TIniFile;
begin
  ForceDirectories(ExtractFileDir(SettingsFile));
  Ini := TIniFile.Create(SettingsFile);
  try
    Ini.WriteString(SECTION, 'host', ASettings.Host);
    Ini.WriteInteger(SECTION, 'port', ASettings.Port);
    Ini.WriteString(SECTION, 'service', ASettings.Service);
    Ini.WriteString(SECTION, 'user', ASettings.User);
    Ini.WriteString(SECTION, 'client_folder', ASettings.ClientFolder);
    if ARememberPassword then
      Ini.WriteString(SECTION, 'password', ASettings.Password)
    else
      Ini.DeleteKey(SECTION, 'password');
  finally
    Ini.Free;
  end;
end;

type
  { The dialog is built in code (no .lfm), so the whole layout reads top to bottom here. }
  TConnectionDialog = class(TForm)
  private
    FHost, FService, FUser, FPassword, FFolder: TEdit;
    FPort: TSpinEdit;
    FRemember: TCheckBox;
    function AddRow(const ACaption: string; AControl: TControl; ATop: Integer): Integer;
    procedure ChooseFolder(Sender: TObject);
  public
    constructor CreateDialog(const AMessage: string);
  end;

function TConnectionDialog.AddRow(const ACaption: string; AControl: TControl; ATop: Integer): Integer;
var
  L: TLabel;
begin
  L := TLabel.Create(Self);
  L.Parent := Self;
  L.Caption := ACaption;
  L.Left := 16;
  L.Top := ATop + 4;
  AControl.Parent := Self;
  AControl.Left := 190;
  AControl.Top := ATop;
  AControl.Width := 300;
  Result := ATop + 34;
end;

procedure TConnectionDialog.ChooseFolder(Sender: TObject);
var
  D: TSelectDirectoryDialog;
begin
  D := TSelectDirectoryDialog.Create(Self);
  try
    D.Title := 'Pasta do Oracle Instant Client';
    if FFolder.Text <> '' then
      D.InitialDir := FFolder.Text;
    if D.Execute then
      FFolder.Text := D.FileName;
  finally
    D.Free;
  end;
end;

constructor TConnectionDialog.CreateDialog(const AMessage: string);
var
  Y: Integer;
  Info: TLabel;
  Browse, Ok, Cancel: TButton;
begin
  inherited CreateNew(nil);
  Caption := 'Conectar ao banco do observatório';
  BorderStyle := bsDialog;
  Position := poScreenCenter;
  Width := 600;
  Y := 16;
  Info := TLabel.Create(Self);
  Info.Parent := Self;
  Info.Left := 16;
  Info.Top := Y;
  // fixed area for the message (up to 7 lines): an auto-sized label would only know
  // its height after the layout, when the fields below are already placed
  Info.AutoSize := False;
  Info.WordWrap := True;
  Info.Width := 560;
  Info.Height := 120;
  if AMessage <> '' then
    Info.Caption := AMessage
  else
    Info.Caption := 'O banco é o do aviation-otp-observatory (python tasks.py up). ' +
                    'O usuário OTP é o dono do esquema estrela.';
  Y := Y + Info.Height + 8;

  FHost := TEdit.Create(Self);
  Y := AddRow('Servidor', FHost, Y);
  FPort := TSpinEdit.Create(Self);
  FPort.MinValue := 1;
  FPort.MaxValue := 65535;
  Y := AddRow('Porta', FPort, Y);
  FService := TEdit.Create(Self);
  Y := AddRow('Serviço', FService, Y);
  FUser := TEdit.Create(Self);
  Y := AddRow('Usuário', FUser, Y);
  FPassword := TEdit.Create(Self);
  FPassword.PasswordChar := '*';
  Y := AddRow('Senha', FPassword, Y);
  FFolder := TEdit.Create(Self);
  FFolder.TextHint := '(vazio: o do sistema)';
  AddRow('Pasta do Instant Client', FFolder, Y);
  FFolder.Width := 260;
  Browse := TButton.Create(Self);
  Browse.Parent := Self;
  Browse.Caption := '...';
  Browse.Left := 456;
  Browse.Top := Y;
  Browse.Width := 34;
  Browse.OnClick := @ChooseFolder;
  Y := Y + 34;
  FRemember := TCheckBox.Create(Self);
  FRemember.Parent := Self;
  FRemember.Caption := 'Lembrar a senha neste computador';
  FRemember.Left := 190;
  FRemember.Top := Y;
  Y := Y + 40;

  Ok := TButton.Create(Self);
  Ok.Parent := Self;
  Ok.Caption := 'Conectar';
  Ok.Default := True;
  Ok.ModalResult := mrOk;
  Ok.SetBounds(310, Y, 90, 30);
  Cancel := TButton.Create(Self);
  Cancel.Parent := Self;
  Cancel.Caption := 'Sair';
  Cancel.Cancel := True;
  Cancel.ModalResult := mrCancel;
  Cancel.SetBounds(400, Y, 90, 30);
  Height := Y + 50;
end;

function EditSettings(var ASettings: TConnectionSettings; var ARememberPassword: Boolean;
  const AMessage: string): Boolean;
var
  D: TConnectionDialog;
begin
  D := TConnectionDialog.CreateDialog(AMessage);
  try
    D.FHost.Text := ASettings.Host;
    D.FPort.Value := ASettings.Port;
    D.FService.Text := ASettings.Service;
    D.FUser.Text := ASettings.User;
    D.FPassword.Text := ASettings.Password;
    D.FFolder.Text := ASettings.ClientFolder;
    D.FRemember.Checked := ARememberPassword;
    if ASettings.Password = '' then
      D.ActiveControl := D.FPassword;
    Result := D.ShowModal = mrOk;
    if Result then
    begin
      ASettings.Host := Trim(D.FHost.Text);
      ASettings.Port := D.FPort.Value;
      ASettings.Service := Trim(D.FService.Text);
      ASettings.User := Trim(D.FUser.Text);
      ASettings.Password := D.FPassword.Text;
      ASettings.ClientFolder := Trim(D.FFolder.Text);
      ARememberPassword := D.FRemember.Checked;
      SaveSettings(ASettings, ARememberPassword);
    end;
  finally
    D.Free;
  end;
end;

end.
