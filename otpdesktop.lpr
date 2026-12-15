{ Observatório de Pontualidade Aérea — desktop.
  The same screens as the APEX application (aviation-otp-apex), reading the
  observatory's Oracle database (aviation-otp-observatory) directly. }
program otpdesktop;

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  Interfaces, Forms, tachartlazaruspkg,
  otpdata, otpconfig, mainform;

{$R *.res}

begin
  RequireDerivedFormResource := False;   // the windows are built in code, without .lfm files
  Application.Scaled := True;
  Application.Title := 'Observatório de Pontualidade Aérea';
  Application.Initialize;
  Application.CreateForm(TMainForm, MainWindow);
  Application.Run;
end.
