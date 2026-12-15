{ Data access: the connection to the observatory's Oracle database and the queries
  behind each screen.

  The app reads the observatory's star schema (owner OTP) directly, with no APEX,
  ORDS or OTP_APP layer in between. Every query follows the same rule as the APEX
  application: add the additive measures first (flights, cancelled, measurable,
  on time) and divide afterwards, so percentages are right for any period.

  The common filter (first month, last month, line type) is a WITH clause that
  every query starts from; see FILTER_CTE. }
unit otpdata;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, DB, SQLDB, OracleConnection;

type
  { Connection settings, kept in connection.ini (see otpconfig.pas). }
  TConnectionSettings = record
    Host: string;          // e.g. localhost
    Port: Integer;         // 1521
    Service: string;       // service name of the pluggable database, FREEPDB1
    User: string;          // OTP, the owner of the star schema
    Password: string;
    ClientFolder: string;  // folder of Oracle Instant Client (empty: the system's library path)
  end;

  { The filters at the top of the window. Empty strings mean "all". }
  TFilter = record
    FirstMonth: string;    // 'YYYY-MM'
    LastMonth: string;     // 'YYYY-MM'
    LineType: string;      // N, I, C, G
  end;

  { One open connection and the queries that run on it. Each query function
    returns an open dataset that the caller frees. }
  TOtpData = class
  private
    FConnection: TOracleConnection;
    FTransaction: TSQLTransaction;
    function Query(const ASql: string; const AFilter: TFilter): TSQLQuery;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Connect(const ASettings: TConnectionSettings);
    procedure Disconnect;
    function Connected: Boolean;
    function Description: string;
    function Months: TSQLQuery;
    function Totals(const AFilter: TFilter): TSQLQuery;
    function ByMonth(const AFilter: TFilter): TSQLQuery;
    function Airlines(const AFilter: TFilter): TSQLQuery;
    function Airports(const AFilter: TFilter): TSQLQuery;
    function ByHour(const AFilter: TFilter): TSQLQuery;
    function ByWeekday(const AFilter: TFilter): TSQLQuery;
  end;

{ Loads Oracle's client library (libclntsh on Linux, oci.dll on Windows) from
  AFolder, or from the system's library path when AFolder is empty. Raises an
  exception with a readable message (in Portuguese, shown to the user) when it
  is not found. }
procedure LoadOracleClient(const AFolder: string);

implementation

uses
  ocidyn;

const
  { The common filter. nvl() turns an empty month into "no limit"; the line type
    test keeps flights whose line type is unknown when no type is chosen
    (the same as ":t is null or line_type = :t", with each parameter once,
    because SQLdb binds Oracle parameters by position). }
  FILTER_CTE =
    'with f as ( ' +
    '  select * from otp.fact_flight ' +
    '   where month_start between nvl(to_date(:first_month, ''YYYY-MM''), date ''1900-01-01'') ' +
    '                         and nvl(to_date(:last_month, ''YYYY-MM''), date ''9999-12-01'') ' +
    '     and nvl(line_type, ''~'') = nvl(:line_type, nvl(line_type, ''~'')) ) ';

  SQL_MONTHS =
    'select distinct to_char(month_start, ''YYYY-MM'') as month_label ' +
    '  from otp.fact_flight order by 1 desc';

  SQL_TOTALS = FILTER_CTE +
    'select count(*) as flights, sum(is_cancelled) as cancelled, ' +
    '       sum(is_measurable) as measurable, sum(on_time_15) as on_time ' +
    '  from f';

  SQL_BY_MONTH = FILTER_CTE +
    'select to_char(month_start, ''YYYY-MM'') as month_label, ' +
    '       round(100 * sum(on_time_15) / nullif(sum(is_measurable), 0), 1) as on_time_pct, ' +
    '       count(*) - sum(is_cancelled) as flown, ' +
    '       sum(is_cancelled) as cancelled ' +
    '  from f group by month_start order by month_start';

  SQL_AIRLINES = FILTER_CTE +
    'select a.airline_icao, coalesce(a.airline_name, a.airline_icao) as airline_name, ' +
    '       a.nationality, count(*) as flights, sum(f.is_cancelled) as cancelled, ' +
    '       round(100 * sum(f.on_time_15) / nullif(sum(f.is_measurable), 0), 1) as on_time_pct, ' +
    '       round(100 * sum(f.is_cancelled) / nullif(count(*), 0), 1) as cancelled_pct ' +
    '  from f join otp.dim_airline a on a.airline_key = f.airline_key ' +
    ' group by a.airline_icao, a.airline_name, a.nationality ' +
    ' order by flights desc';

  SQL_AIRPORTS = FILTER_CTE +
    'select o.airport_icao, coalesce(o.airport_name, o.city, o.airport_icao) as airport_name, ' +
    '       o.city, o.state_uf, o.country_name, o.latitude, o.longitude, ' +
    '       count(*) as departures, ' +
    '       round(100 * sum(f.on_time_15) / nullif(sum(f.is_measurable), 0), 1) as on_time_pct, ' +
    '       round(100 * sum(f.is_cancelled) / nullif(count(*), 0), 1) as cancelled_pct ' +
    '  from f join otp.dim_airport o on o.airport_key = f.orig_airport_key ' +
    ' group by o.airport_icao, o.airport_name, o.city, o.state_uf, o.country_name, ' +
    '          o.latitude, o.longitude ' +
    ' order by departures desc';

  SQL_BY_HOUR = FILTER_CTE +
    'select h.hour_key, ' +
    '       round(100 * sum(f.on_time_15) / nullif(sum(f.is_measurable), 0), 1) as on_time_pct, ' +
    '       count(*) as flights ' +
    '  from f join otp.dim_hour h on h.hour_key = f.dep_hour ' +
    ' group by h.hour_key order by h.hour_key';

  SQL_BY_WEEKDAY = FILTER_CTE +
    'select d.iso_day_of_week, d.day_name_pt, ' +
    '       round(100 * sum(f.on_time_15) / nullif(sum(f.is_measurable), 0), 1) as on_time_pct, ' +
    '       count(*) as flights ' +
    '  from f join otp.dim_date d on d.date_key = f.date_key ' +
    ' group by d.iso_day_of_week, d.day_name_pt order by d.iso_day_of_week';

procedure LoadOracleClient(const AFolder: string);
var
  Candidates: TStringList;
  Found: TSearchRec;
  Name, Tried: string;
begin
  if OCILoadedLibrary <> '' then
    Exit;                                   // already loaded in this session
  Candidates := TStringList.Create;
  try
    {$IFDEF WINDOWS}
    if AFolder <> '' then
      Candidates.Add(IncludeTrailingPathDelimiter(AFolder) + 'oci.dll');
    Candidates.Add('oci.dll');
    {$ELSE}
    if AFolder <> '' then
    begin
      Candidates.Add(IncludeTrailingPathDelimiter(AFolder) + 'libclntsh.so');
      // Instant Client zips name the file with its version (libclntsh.so.23.1)
      if FindFirst(IncludeTrailingPathDelimiter(AFolder) + 'libclntsh.so.*', faAnyFile, Found) = 0 then
      begin
        repeat
          Candidates.Add(IncludeTrailingPathDelimiter(AFolder) + Found.Name);
        until FindNext(Found) <> 0;
        FindClose(Found);
      end;
    end;
    Candidates.Add('libclntsh.so');
    {$ENDIF}
    Tried := '';
    for Name in Candidates do
      try
        InitialiseOCI(Name);
        Exit;
      except
        on E: Exception do
          Tried := Tried + LineEnding + '  ' + Name;
      end;
    raise Exception.Create(
      'Não encontrei o cliente do Oracle (Oracle Instant Client).' + LineEnding +
      'Procurei em:' + Tried + LineEnding + LineEnding +
      'Instale o Instant Client Basic (ou Basic Light) e informe a pasta dele na tela de conexão.');
  finally
    Candidates.Free;
  end;
end;

{ An empty filter is NULL in the database (nvl() then means "no limit"). }
procedure SetText(AParam: TParam; const AValue: string);
begin
  AParam.DataType := ftString;
  if AValue = '' then
    AParam.Clear
  else
    AParam.AsString := AValue;
end;

{ TOtpData }

constructor TOtpData.Create;
begin
  inherited Create;
  FConnection := TOracleConnection.Create(nil);
  FTransaction := TSQLTransaction.Create(nil);
  FConnection.Transaction := FTransaction;
  FTransaction.DataBase := FConnection;
  FConnection.CharSet := 'UTF8';            // accents in airline and airport names
  FConnection.LoginPrompt := False;
end;

destructor TOtpData.Destroy;
begin
  Disconnect;
  FTransaction.Free;
  FConnection.Free;
  inherited Destroy;
end;

procedure TOtpData.Connect(const ASettings: TConnectionSettings);
begin
  Disconnect;
  LoadOracleClient(ASettings.ClientFolder);
  // Easy Connect: TOracleConnection builds //HostName/DatabaseName
  FConnection.HostName := Format('%s:%d', [ASettings.Host, ASettings.Port]);
  FConnection.DatabaseName := ASettings.Service;
  FConnection.UserName := ASettings.User;
  FConnection.Password := ASettings.Password;
  FConnection.Open;
  FTransaction.StartTransaction;            // read-only use: never committed
end;

procedure TOtpData.Disconnect;
begin
  if FTransaction.Active then
    FTransaction.Rollback;
  if FConnection.Connected then
    FConnection.Close;
end;

function TOtpData.Connected: Boolean;
begin
  Result := FConnection.Connected;
end;

function TOtpData.Description: string;
begin
  Result := Format('%s@//%s/%s', [FConnection.UserName, FConnection.HostName, FConnection.DatabaseName]);
end;

function TOtpData.Query(const ASql: string; const AFilter: TFilter): TSQLQuery;
begin
  Result := TSQLQuery.Create(nil);
  try
    Result.DataBase := FConnection;
    Result.Transaction := FTransaction;
    Result.SQL.Text := ASql;
    if Result.Params.FindParam('first_month') <> nil then
    begin
      SetText(Result.ParamByName('first_month'), AFilter.FirstMonth);
      SetText(Result.ParamByName('last_month'), AFilter.LastMonth);
      SetText(Result.ParamByName('line_type'), AFilter.LineType);
    end;
    Result.Open;
  except
    Result.Free;
    raise;
  end;
end;

function TOtpData.Months: TSQLQuery;
begin
  Result := Query(SQL_MONTHS, Default(TFilter));
end;

function TOtpData.Totals(const AFilter: TFilter): TSQLQuery;
begin
  Result := Query(SQL_TOTALS, AFilter);
end;

function TOtpData.ByMonth(const AFilter: TFilter): TSQLQuery;
begin
  Result := Query(SQL_BY_MONTH, AFilter);
end;

function TOtpData.Airlines(const AFilter: TFilter): TSQLQuery;
begin
  Result := Query(SQL_AIRLINES, AFilter);
end;

function TOtpData.Airports(const AFilter: TFilter): TSQLQuery;
begin
  Result := Query(SQL_AIRPORTS, AFilter);
end;

function TOtpData.ByHour(const AFilter: TFilter): TSQLQuery;
begin
  Result := Query(SQL_BY_HOUR, AFilter);
end;

function TOtpData.ByWeekday(const AFilter: TFilter): TSQLQuery;
begin
  Result := Query(SQL_BY_WEEKDAY, AFilter);
end;

end.
