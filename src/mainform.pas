{ The main window: the filters at the top and one tab per screen of the APEX
  application (Painel, Companhias, Aeroportos, Horários).

  Everything is built in code, without a form designer file (.lfm), so the
  layout can be read and changed here like any other code. Each tab has a
  Build* procedure (the controls) and a Show* procedure (the data). }
unit mainform;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, StdCtrls, ExtCtrls, ComCtrls, Grids,
  Dialogs, DB, SQLDB,
  TAGraph, TASeries, TASources, TAChartUtils, TAStyles, TATools, TATypes, TALegend,
  otpdata, otpconfig;

type
  TColumnKind = (ckText, ckInteger, ckPercent, ckNumber);

  TColumn = record
    Field: string;
    Title: string;
    Kind: TColumnKind;
  end;

  TMainForm = class(TForm)
  private
    FData: TOtpData;
    FStarted: Boolean;
    FLoadingFilters: Boolean;
    // filters
    FFirstMonth, FLastMonth, FLineType: TComboBox;
    FConnectionLabel: TLabel;
    FStatus: TStatusBar;
    FPages: TPageControl;
    // Painel
    FCards: array[0..3] of TLabel;
    FChartOnTime, FChartFlights: TChart;
    FSourceOnTime, FSourceFlights: TListChartSource;
    // Companhias
    FChartAirlines: TChart;
    FSourceAirlines: TListChartSource;
    FGridAirlines: TStringGrid;
    // Aeroportos
    FChartMap: TChart;
    FSourceMap: TListChartSource;
    FGridAirports: TStringGrid;
    // Horários
    FChartHours, FChartWeekdays: TChart;
    FSourceHours, FSourceWeekdays: TListChartSource;
    FColumns: array of array of TColumn;   // per grid (Tag), for sorting

    procedure BuildFilters;
    procedure BuildDashboard(ATab: TTabSheet);
    procedure BuildAirlines(ATab: TTabSheet);
    procedure BuildAirports(ATab: TTabSheet);
    procedure BuildHours(ATab: TTabSheet);
    function NewTab(const ACaption: string): TTabSheet;
    function NewChart(AParent: TWinControl; const ATitle: string; AAlign: TAlign): TChart;
    function NewBars(AChart: TChart; ASource: TListChartSource; AColor: TColor): TBarSeries;
    function NewGrid(AParent: TWinControl; const AColumns: array of TColumn): TStringGrid;
    procedure ExportGrid(Sender: TObject);
    procedure GridCompare(Sender: TObject; ACol, ARow, BCol, BRow: Integer; var Result: Integer);
    procedure MapHint(ATool: TDataPointHintTool; const APoint: TPoint; var AHint: String);
    procedure CardsResize(Sender: TObject);
    procedure CloseTimer(Sender: TObject);

    procedure FormShow(Sender: TObject);
    procedure FilterChanged(Sender: TObject);
    procedure ConnectionClick(Sender: TObject);
    function ConnectInteractive(const AFirstMessage: string): Boolean;
    procedure LoadMonths;
    function CurrentFilter: TFilter;
    procedure RefreshAll;
    procedure ShowDashboard(const AFilter: TFilter);
    procedure ShowAirlines(const AFilter: TFilter);
    procedure ShowAirports(const AFilter: TFilter);
    procedure ShowHours(const AFilter: TFilter);
    procedure FillGrid(AGrid: TStringGrid; AQuery: TSQLQuery);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

const
  APP_VERSION = '0.1.0';   // also in otpdesktop.lpi (VersionInfo) and CHANGELOG.md

var
  MainWindow: TMainForm;

implementation

var
  BR: TFormatSettings;   // numbers the Brazilian way: 1.234.567 and 87,4

const
  LINE_TYPES: array[0..4] of array[0..1] of string = (
    ('(todos)', ''), ('Doméstico', 'N'), ('Internacional', 'I'), ('Cargueiro', 'C'), ('Outros', 'G'));

  AIRLINE_COLUMNS: array[0..6] of TColumn = (
    (Field: 'airline_icao'; Title: 'ICAO'; Kind: ckText),
    (Field: 'airline_name'; Title: 'Companhia'; Kind: ckText),
    (Field: 'nationality'; Title: 'Nacionalidade'; Kind: ckText),
    (Field: 'flights'; Title: 'Voos'; Kind: ckInteger),
    (Field: 'cancelled'; Title: 'Cancelados'; Kind: ckInteger),
    (Field: 'on_time_pct'; Title: 'Pontualidade %'; Kind: ckPercent),
    (Field: 'cancelled_pct'; Title: 'Cancelados %'; Kind: ckPercent));

  AIRPORT_COLUMNS: array[0..7] of TColumn = (
    (Field: 'airport_icao'; Title: 'ICAO'; Kind: ckText),
    (Field: 'airport_name'; Title: 'Aeroporto'; Kind: ckText),
    (Field: 'city'; Title: 'Cidade'; Kind: ckText),
    (Field: 'state_uf'; Title: 'UF'; Kind: ckText),
    (Field: 'country_name'; Title: 'País'; Kind: ckText),
    (Field: 'departures'; Title: 'Partidas'; Kind: ckInteger),
    (Field: 'on_time_pct'; Title: 'Pontualidade %'; Kind: ckPercent),
    (Field: 'cancelled_pct'; Title: 'Cancelados %'; Kind: ckPercent));

  COLOR_ON_TIME = TColor($00A86B2E);      // blue (BGR)
  COLOR_FLOWN = TColor($00A86B2E);
  COLOR_CANCELLED = TColor($003C3CD6);    // red
  COLOR_GOOD = TColor($0050A028);         // green
  COLOR_MEDIUM = TColor($0000B4E6);       // amber
  COLOR_BAD = TColor($003C3CD6);          // red

function FormatValue(AField: TField; AKind: TColumnKind): string;
begin
  if AField.IsNull then
    Exit('');
  case AKind of
    ckInteger: Result := FormatFloat('#,##0', AField.AsFloat, BR);
    ckPercent: Result := FormatFloat('0.0', AField.AsFloat, BR);
    ckNumber: Result := FormatFloat('0.####', AField.AsFloat, BR);
  else
    Result := AField.AsString;
  end;
end;

function OnTimeColor(APct: Double): TColor;
begin
  if APct >= 85 then
    Result := COLOR_GOOD
  else if APct >= 70 then
    Result := COLOR_MEDIUM
  else
    Result := COLOR_BAD;
end;

{ TMainForm }

constructor TMainForm.Create(AOwner: TComponent);
begin
  // CreateNew: no .lfm resource; the window is built below.
  inherited CreateNew(AOwner);
  Caption := 'Observatório de Pontualidade Aérea ' + APP_VERSION;
  Width := 1200;
  Height := 800;
  Position := poScreenCenter;
  OnShow := @FormShow;
  FData := TOtpData.Create;

  BuildFilters;
  FPages := TPageControl.Create(Self);
  FPages.Parent := Self;
  FPages.Align := alClient;
  BuildDashboard(NewTab('Painel'));
  BuildAirlines(NewTab('Companhias'));
  BuildAirports(NewTab('Aeroportos'));
  BuildHours(NewTab('Horários'));

  FStatus := TStatusBar.Create(Self);
  FStatus.Parent := Self;
  FStatus.SimplePanel := True;
end;

destructor TMainForm.Destroy;
begin
  FData.Free;
  inherited Destroy;
end;

{ ------------------------------------------------------------------ building }

procedure TMainForm.BuildFilters;
var
  Bar: TPanel;
  X: Integer;
  B: TButton;
  I: Integer;

  function AddCombo(const ACaption: string; AWidth: Integer): TComboBox;
  var
    L: TLabel;
  begin
    L := TLabel.Create(Self);
    L.Parent := Bar;
    L.Caption := ACaption;
    L.Left := X;
    L.Top := 14;
    X := X + L.Canvas.TextWidth(ACaption) + 8;
    Result := TComboBox.Create(Self);
    Result.Parent := Bar;
    Result.Style := csDropDownList;
    Result.Left := X;
    Result.Top := 10;
    Result.Width := AWidth;
    Result.OnChange := @FilterChanged;
    X := X + AWidth + 24;
  end;

begin
  Bar := TPanel.Create(Self);
  Bar.Parent := Self;
  Bar.Align := alTop;
  Bar.Height := 46;
  Bar.BevelOuter := bvNone;
  X := 12;
  FFirstMonth := AddCombo('Mês inicial', 110);
  FLastMonth := AddCombo('Mês final', 110);
  FLineType := AddCombo('Tipo de linha', 150);
  for I := Low(LINE_TYPES) to High(LINE_TYPES) do
    FLineType.Items.Add(LINE_TYPES[I][0]);
  FLineType.ItemIndex := 0;

  B := TButton.Create(Self);
  B.Parent := Bar;
  B.Caption := 'Conexão...';
  B.Anchors := [akTop, akRight];
  B.SetBounds(Bar.Width - 112, 9, 100, 28);
  B.OnClick := @ConnectionClick;
  FConnectionLabel := TLabel.Create(Self);
  FConnectionLabel.Parent := Bar;
  FConnectionLabel.Anchors := [akTop, akRight];
  FConnectionLabel.Alignment := taRightJustify;
  FConnectionLabel.AutoSize := False;
  FConnectionLabel.SetBounds(Bar.Width - 470, 14, 350, 20);
  FConnectionLabel.Font.Color := clGrayText;
end;

function TMainForm.NewTab(const ACaption: string): TTabSheet;
begin
  Result := TTabSheet.Create(FPages);
  Result.PageControl := FPages;
  Result.Caption := ACaption;
end;

function TMainForm.NewChart(AParent: TWinControl; const ATitle: string; AAlign: TAlign): TChart;
begin
  Result := TChart.Create(Self);
  Result.Parent := AParent;
  Result.Align := AAlign;
  Result.Title.Text.Text := ATitle;
  Result.Title.Visible := True;
  Result.Title.Font.Style := [fsBold];
  Result.BackColor := clWhite;
  Result.Color := clWhite;
  Result.Legend.Visible := False;
  Result.LeftAxis.Grid.Color := clSilver;
  Result.BottomAxis.Grid.Visible := False;
end;

function TMainForm.NewBars(AChart: TChart; ASource: TListChartSource; AColor: TColor): TBarSeries;
begin
  Result := TBarSeries.Create(AChart);
  Result.Source := ASource;
  Result.SeriesColor := AColor;
  Result.BarBrush.Color := AColor;
  Result.BarPen.Color := AColor;
  Result.BarWidthPercent := 70;
  AChart.AddSeries(Result);
end;

function TMainForm.NewGrid(AParent: TWinControl; const AColumns: array of TColumn): TStringGrid;
var
  I: Integer;
begin
  Result := TStringGrid.Create(Self);
  Result.Parent := AParent;
  Result.Align := alClient;
  Result.FixedCols := 0;
  Result.RowCount := 1;
  Result.ColCount := Length(AColumns);
  Result.Options := Result.Options + [goRowSelect, goColSizing, goThumbTracking] - [goRangeSelect];
  Result.ColumnClickSorts := True;      // click a title to sort
  Result.OnCompareCells := @GridCompare;
  Result.Tag := Length(FColumns);
  SetLength(FColumns, Length(FColumns) + 1);
  SetLength(FColumns[Result.Tag], Length(AColumns));
  for I := 0 to High(AColumns) do
  begin
    FColumns[Result.Tag][I] := AColumns[I];
    Result.Cells[I, 0] := AColumns[I].Title;
  end;
  Result.AutoSizeColumns;
end;

procedure TMainForm.BuildDashboard(ATab: TTabSheet);
const
  TITLES: array[0..3] of string = ('Voos', 'Pontualidade (até 15 min)', 'Cancelados', 'Voos medidos');
var
  Cards, Charts: TPanel;
  I: Integer;
  Card: TPanel;
  T: TLabel;
  S: TLineSeries;
  Bars: TBarSeries;
  Styles: TChartStyles;
begin
  Cards := TPanel.Create(Self);
  Cards.Parent := ATab;
  Cards.Align := alTop;
  Cards.Height := 96;
  Cards.BevelOuter := bvNone;
  Cards.OnResize := @CardsResize;       // four cards of the same width
  for I := 0 to 3 do
  begin
    Card := TPanel.Create(Self);
    Card.Parent := Cards;
    Card.Tag := I;
    Card.BevelOuter := bvLowered;
    Card.Color := clWhite;
    T := TLabel.Create(Self);
    T.Parent := Card;
    T.Align := alBottom;
    T.Alignment := taCenter;
    T.Caption := TITLES[I];
    T.Font.Color := clGrayText;
    T.BorderSpacing.Bottom := 10;
    T.AutoSize := False;                // same preferred width for every card
    T.Height := 22;
    FCards[I] := TLabel.Create(Self);
    FCards[I].Parent := Card;
    FCards[I].Align := alClient;
    FCards[I].Alignment := taCenter;
    FCards[I].Layout := tlCenter;
    FCards[I].Font.Size := 20;
    FCards[I].Font.Style := [fsBold];
    FCards[I].Caption := '—';
    FCards[I].AutoSize := False;
  end;

  Charts := TPanel.Create(Self);
  Charts.Parent := ATab;
  Charts.Align := alClient;
  Charts.BevelOuter := bvNone;
  Charts.ChildSizing.Layout := cclLeftToRightThenTopToBottom;
  Charts.ChildSizing.ControlsPerLine := 2;
  Charts.ChildSizing.EnlargeHorizontal := crsHomogenousChildResize;
  Charts.ChildSizing.EnlargeVertical := crsHomogenousChildResize;
  Charts.ChildSizing.HorizontalSpacing := 8;

  FChartOnTime := NewChart(Charts, 'Pontualidade por mês (%)', alNone);
  FSourceOnTime := TListChartSource.Create(Self);
  S := TLineSeries.Create(FChartOnTime);
  S.Source := FSourceOnTime;
  S.SeriesColor := COLOR_ON_TIME;
  S.LinePen.Width := 2;
  S.ShowPoints := True;
  S.Pointer.Style := psCircle;
  S.Pointer.Brush.Color := COLOR_ON_TIME;
  FChartOnTime.AddSeries(S);
  FChartOnTime.LeftAxis.Range.Min := 0;
  FChartOnTime.LeftAxis.Range.Max := 100;
  FChartOnTime.LeftAxis.Range.UseMin := True;
  FChartOnTime.LeftAxis.Range.UseMax := True;
  FChartOnTime.BottomAxis.Marks.Source := FSourceOnTime;
  FChartOnTime.BottomAxis.Marks.Style := smsLabel;

  // flown + cancelled stacked in one bar per month (two Y values per point)
  FChartFlights := NewChart(Charts, 'Voos e cancelamentos', alNone);
  FSourceFlights := TListChartSource.Create(Self);
  FSourceFlights.YCount := 2;
  Styles := TChartStyles.Create(Self);
  with Styles.Add do
  begin
    Text := 'Realizados';
    Brush.Color := COLOR_FLOWN;
    Pen.Color := COLOR_FLOWN;
  end;
  with Styles.Add do
  begin
    Text := 'Cancelados';
    Brush.Color := COLOR_CANCELLED;
    Pen.Color := COLOR_CANCELLED;
  end;
  Bars := NewBars(FChartFlights, FSourceFlights, COLOR_FLOWN);
  Bars.Stacked := True;
  FChartFlights.LeftAxis.Range.Min := 0;
  FChartFlights.LeftAxis.Range.UseMin := True;
  Bars.Styles := Styles;
  Bars.Legend.Multiplicity := lmStyle;
  FChartFlights.Legend.Visible := True;
  FChartFlights.Legend.Alignment := laBottomCenter;
  FChartFlights.BottomAxis.Marks.Source := FSourceFlights;
  FChartFlights.BottomAxis.Marks.Style := smsLabel;
end;

procedure TMainForm.BuildAirlines(ATab: TTabSheet);
var
  Bars: TBarSeries;
  Split: TSplitter;
  Tools: TPanel;
  B: TButton;
begin
  FChartAirlines := NewChart(ATab, 'Pontualidade das 15 companhias com mais voos (%)', alTop);
  FChartAirlines.Height := 330;
  FSourceAirlines := TListChartSource.Create(Self);
  Bars := NewBars(FChartAirlines, FSourceAirlines, COLOR_ON_TIME);
  // horizontal bars: X values on the left axis, Y values on the bottom axis
  Bars.AxisIndexX := FChartAirlines.LeftAxis.Index;
  Bars.AxisIndexY := FChartAirlines.BottomAxis.Index;
  FChartAirlines.LeftAxis.Marks.Source := FSourceAirlines;
  FChartAirlines.LeftAxis.Marks.Style := smsLabel;
  FChartAirlines.LeftAxis.Grid.Visible := False;
  FChartAirlines.BottomAxis.Grid.Visible := True;
  FChartAirlines.BottomAxis.Grid.Color := clSilver;
  FChartAirlines.BottomAxis.Range.Min := 0;
  FChartAirlines.BottomAxis.Range.Max := 100;
  FChartAirlines.BottomAxis.Range.UseMin := True;
  FChartAirlines.BottomAxis.Range.UseMax := True;

  Split := TSplitter.Create(Self);
  Split.Parent := ATab;
  Split.Align := alTop;
  Split.Top := FChartAirlines.Height + 1;

  Tools := TPanel.Create(Self);
  Tools.Parent := ATab;
  Tools.Align := alTop;
  Tools.Top := Split.Top + 10;
  Tools.Height := 36;
  Tools.BevelOuter := bvNone;
  Tools.Caption := '   Todas as companhias (clique num título para ordenar)';
  Tools.Alignment := taLeftJustify;
  FGridAirlines := NewGrid(ATab, AIRLINE_COLUMNS);
  B := TButton.Create(Self);
  B.Parent := Tools;
  B.Caption := 'Exportar CSV...';
  B.Align := alRight;
  B.Width := 130;
  B.Tag := PtrInt(FGridAirlines);
  B.OnClick := @ExportGrid;
end;

procedure TMainForm.BuildAirports(ATab: TTabSheet);
var
  MapSide, TableSide, Tools: TPanel;
  Points: TLineSeries;
  Hints: TChartToolset;
  HintTool: TDataPointHintTool;
  Legend: TLabel;
  Split: TSplitter;
  B: TButton;
begin
  // the map on the left, in an almost square area so Brazil keeps its shape;
  // the table of every origin airport on the right
  MapSide := TPanel.Create(Self);
  MapSide.Parent := ATab;
  MapSide.Align := alLeft;
  MapSide.Width := 560;
  MapSide.BevelOuter := bvNone;
  Split := TSplitter.Create(Self);
  Split.Parent := ATab;
  Split.Align := alLeft;
  Split.Left := MapSide.Width + 1;
  TableSide := TPanel.Create(Self);
  TableSide.Parent := ATab;
  TableSide.Align := alClient;
  TableSide.BevelOuter := bvNone;

  FChartMap := NewChart(MapSide, 'Aeroportos de origem (longitude × latitude)', alClient);
  FSourceMap := TListChartSource.Create(Self);
  Points := TLineSeries.Create(FChartMap);
  Points.Source := FSourceMap;
  Points.ShowLines := False;
  Points.ShowPoints := True;
  Points.Pointer.Style := psCircle;
  Points.Pointer.HorizSize := 5;
  Points.Pointer.VertSize := 5;
  Points.ColorEach := cePoint;          // each airport with its punctuality color
  FChartMap.AddSeries(Points);
  // Brazil, more or less: the international airports stay in the table
  FChartMap.BottomAxis.Range.Min := -75;
  FChartMap.BottomAxis.Range.Max := -32;
  FChartMap.LeftAxis.Range.Min := -35;
  FChartMap.LeftAxis.Range.Max := 6;
  FChartMap.BottomAxis.Range.UseMin := True;
  FChartMap.BottomAxis.Range.UseMax := True;
  FChartMap.LeftAxis.Range.UseMin := True;
  FChartMap.LeftAxis.Range.UseMax := True;
  FChartMap.LeftAxis.Grid.Visible := False;

  Hints := TChartToolset.Create(Self);
  HintTool := TDataPointHintTool.Create(Hints);
  HintTool.Toolset := Hints;
  HintTool.OnHint := @MapHint;
  FChartMap.Toolset := Hints;
  FChartMap.ShowHint := True;

  Legend := TLabel.Create(Self);
  Legend.Parent := MapSide;
  Legend.Align := alBottom;
  Legend.WordWrap := True;
  Legend.BorderSpacing.Around := 6;
  Legend.Caption := 'Cor: verde = 85% ou mais no horário · amarelo = de 70% a 85% · ' +
                    'vermelho = abaixo de 70%. Passe o mouse num ponto para ver o aeroporto.';

  Tools := TPanel.Create(Self);
  Tools.Parent := TableSide;
  Tools.Align := alTop;
  Tools.Height := 36;
  Tools.BevelOuter := bvNone;
  Tools.Caption := '   Todos os aeroportos de origem';
  Tools.Alignment := taLeftJustify;
  FGridAirports := NewGrid(TableSide, AIRPORT_COLUMNS);
  B := TButton.Create(Self);
  B.Parent := Tools;
  B.Caption := 'Exportar CSV...';
  B.Align := alRight;
  B.Width := 130;
  B.Tag := PtrInt(FGridAirports);
  B.OnClick := @ExportGrid;
end;

procedure TMainForm.BuildHours(ATab: TTabSheet);
var
  Charts: TPanel;

  function PercentChart(const ATitle: string; out ASource: TListChartSource): TChart;
  begin
    Result := NewChart(Charts, ATitle, alNone);
    ASource := TListChartSource.Create(Self);
    NewBars(Result, ASource, COLOR_ON_TIME);
    Result.LeftAxis.Range.Min := 0;
    Result.LeftAxis.Range.Max := 100;
    Result.LeftAxis.Range.UseMin := True;
    Result.LeftAxis.Range.UseMax := True;
    Result.BottomAxis.Marks.Source := ASource;
    Result.BottomAxis.Marks.Style := smsLabel;
  end;

begin
  Charts := TPanel.Create(Self);
  Charts.Parent := ATab;
  Charts.Align := alClient;
  Charts.BevelOuter := bvNone;
  Charts.ChildSizing.Layout := cclLeftToRightThenTopToBottom;
  Charts.ChildSizing.ControlsPerLine := 2;
  Charts.ChildSizing.EnlargeHorizontal := crsHomogenousChildResize;
  Charts.ChildSizing.EnlargeVertical := crsHomogenousChildResize;
  Charts.ChildSizing.HorizontalSpacing := 8;
  FChartHours := PercentChart('Pontualidade por hora da partida prevista (%)', FSourceHours);
  FChartWeekdays := PercentChart('Pontualidade por dia da semana (%)', FSourceWeekdays);
end;

{ ------------------------------------------------------------------ grids }

procedure TMainForm.FillGrid(AGrid: TStringGrid; AQuery: TSQLQuery);
var
  Cols: array of TColumn;
  R, C: Integer;
begin
  Cols := FColumns[AGrid.Tag];
  AGrid.BeginUpdate;
  try
    AGrid.RowCount := 1;
    R := 1;
    while not AQuery.EOF do
    begin
      AGrid.RowCount := R + 1;
      for C := 0 to High(Cols) do
        AGrid.Cells[C, R] := FormatValue(AQuery.FieldByName(Cols[C].Field), Cols[C].Kind);
      Inc(R);
      AQuery.Next;
    end;
    AGrid.AutoSizeColumns;
  finally
    AGrid.EndUpdate;
  end;
end;

procedure TMainForm.GridCompare(Sender: TObject; ACol, ARow, BCol, BRow: Integer; var Result: Integer);
var
  G: TStringGrid;
  A, B: Double;
begin
  G := Sender as TStringGrid;
  if FColumns[G.Tag][ACol].Kind = ckText then
    Result := AnsiCompareText(G.Cells[ACol, ARow], G.Cells[BCol, BRow])
  else
  begin
    // numbers sort as numbers (1.234 after 987), and blanks last
    A := StrToFloatDef(StringReplace(G.Cells[ACol, ARow], '.', '', [rfReplaceAll]), -1, BR);
    B := StrToFloatDef(StringReplace(G.Cells[BCol, BRow], '.', '', [rfReplaceAll]), -1, BR);
    if A < B then Result := -1 else if A > B then Result := 1 else Result := 0;
  end;
  if G.SortOrder = soDescending then
    Result := -Result;
end;

procedure TMainForm.ExportGrid(Sender: TObject);
var
  Grid: TStringGrid;
  D: TSaveDialog;
begin
  Grid := TStringGrid(PtrInt((Sender as TButton).Tag));
  D := TSaveDialog.Create(Self);
  try
    D.Title := 'Exportar para CSV';
    D.DefaultExt := 'csv';
    D.Filter := 'CSV (separado por ponto e vírgula)|*.csv';
    D.Options := D.Options + [ofOverwritePrompt];
    if D.Execute then
    begin
      Grid.SaveToCSVFile(D.FileName, ';', True);
      FStatus.SimpleText := 'Exportado: ' + D.FileName;
    end;
  finally
    D.Free;
  end;
end;

procedure TMainForm.CloseTimer(Sender: TObject);
begin
  (Sender as TTimer).Enabled := False;
  Close;
end;

procedure TMainForm.CardsResize(Sender: TObject);
const
  GAP = 8;
var
  P: TPanel;
  I, W: Integer;
begin
  P := Sender as TPanel;
  W := (P.ClientWidth - 5 * GAP) div 4;
  for I := 0 to P.ControlCount - 1 do
    P.Controls[I].SetBounds(GAP + P.Controls[I].Tag * (W + GAP), GAP, W, P.ClientHeight - 2 * GAP);
end;

procedure TMainForm.MapHint(ATool: TDataPointHintTool; const APoint: TPoint; var AHint: String);
begin
  if ATool.PointIndex >= 0 then
    AHint := FSourceMap.Item[ATool.PointIndex]^.Text;
end;

{ ------------------------------------------------------------------ connection and filters }

procedure TMainForm.FormShow(Sender: TObject);
begin
  if FStarted then
    Exit;
  FStarted := True;
  // --sem-conexao: opens the window without a database (to look at the layout,
  // and for the start-up check in CI)
  if Application.HasOption('sem-conexao') then
  begin
    FStatus.SimpleText := 'Sem conexão (--sem-conexao).';
    // --sair-depois=N closes the window after N seconds (CI: the app started and drew)
    if Application.HasOption('sair-depois') then
      with TTimer.Create(Self) do
      begin
        Interval := 1000 * StrToIntDef(Application.GetOptionValue('sair-depois'), 3);
        OnTimer := @CloseTimer;
      end;
    Exit;
  end;
  if not ConnectInteractive('') then
  begin
    Application.Terminate;
    Exit;
  end;
  LoadMonths;
  RefreshAll;
end;

function TMainForm.ConnectInteractive(const AFirstMessage: string): Boolean;
var
  Settings: TConnectionSettings;
  Remember, Ask: Boolean;
  Msg: string;
begin
  Settings := LoadSettings(Remember);
  Msg := AFirstMessage;
  Ask := (Settings.Password = '') or (Msg <> '');
  repeat
    if Ask and not EditSettings(Settings, Remember, Msg) then
      Exit(False);
    Ask := True;
    try
      Screen.Cursor := crHourGlass;
      try
        FData.Connect(Settings);
      finally
        Screen.Cursor := crDefault;
      end;
      FConnectionLabel.Caption := FData.Description;
      FStatus.SimpleText := 'Conectado: ' + FData.Description;
      Exit(True);
    except
      on E: Exception do
        Msg := 'Não foi possível conectar:' + LineEnding + E.Message;
    end;
  until False;
end;

procedure TMainForm.ConnectionClick(Sender: TObject);
begin
  if ConnectInteractive('Altere a conexão e clique em Conectar.') then
  begin
    LoadMonths;
    RefreshAll;
  end;
end;

procedure TMainForm.LoadMonths;
var
  Q: TSQLQuery;
begin
  FLoadingFilters := True;
  try
    FFirstMonth.Items.Clear;
    FLastMonth.Items.Clear;
    FFirstMonth.Items.Add('(todos)');
    FLastMonth.Items.Add('(todos)');
    Q := FData.Months;
    try
      while not Q.EOF do
      begin
        FFirstMonth.Items.Add(Q.FieldByName('month_label').AsString);
        FLastMonth.Items.Add(Q.FieldByName('month_label').AsString);
        Q.Next;
      end;
    finally
      Q.Free;
    end;
    FFirstMonth.ItemIndex := 0;
    FLastMonth.ItemIndex := 0;
    if FFirstMonth.Items.Count = 1 then
      FStatus.SimpleText := 'O esquema estrela está vazio: carregue dados no observatório (python tasks.py load).';
  finally
    FLoadingFilters := False;
  end;
end;

function TMainForm.CurrentFilter: TFilter;
begin
  Result := Default(TFilter);
  if FFirstMonth.ItemIndex > 0 then
    Result.FirstMonth := FFirstMonth.Text;
  if FLastMonth.ItemIndex > 0 then
    Result.LastMonth := FLastMonth.Text;
  if FLineType.ItemIndex > 0 then
    Result.LineType := LINE_TYPES[FLineType.ItemIndex][1];
end;

procedure TMainForm.FilterChanged(Sender: TObject);
begin
  // like the APEX application: changing a filter redraws every screen
  if not FLoadingFilters and FData.Connected then
    RefreshAll;
end;

{ ------------------------------------------------------------------ data }

procedure TMainForm.RefreshAll;
var
  F: TFilter;
  Started: QWord;
begin
  F := CurrentFilter;
  Started := GetTickCount64;
  Screen.Cursor := crHourGlass;
  try
    try
      ShowDashboard(F);
      ShowAirlines(F);
      ShowAirports(F);
      ShowHours(F);
      FStatus.SimpleText := Format('Conectado: %s · atualizado em %.1f s',
        [FData.Description, (GetTickCount64 - Started) / 1000], BR);
    except
      on E: Exception do
      begin
        FStatus.SimpleText := 'Erro: ' + E.Message;
        MessageDlg('Erro ao consultar o banco', E.Message, mtError, [mbOK], 0);
      end;
    end;
  finally
    Screen.Cursor := crDefault;
  end;
end;

procedure TMainForm.ShowDashboard(const AFilter: TFilter);
var
  Q: TSQLQuery;
  I: Integer;
  Flights, Measurable: Double;
begin
  Q := FData.Totals(AFilter);
  try
    Flights := Q.FieldByName('flights').AsFloat;
    Measurable := Q.FieldByName('measurable').AsFloat;
    FCards[0].Caption := FormatFloat('#,##0', Flights, BR);
    if Measurable > 0 then
      FCards[1].Caption := FormatFloat('0.0', 100 * Q.FieldByName('on_time').AsFloat / Measurable, BR) + ' %'
    else
      FCards[1].Caption := '—';
    if Flights > 0 then
      FCards[2].Caption := FormatFloat('0.0', 100 * Q.FieldByName('cancelled').AsFloat / Flights, BR) + ' %'
    else
      FCards[2].Caption := '—';
    FCards[3].Caption := FormatFloat('#,##0', Measurable, BR);
  finally
    Q.Free;
  end;

  FSourceOnTime.Clear;
  FSourceFlights.Clear;
  Q := FData.ByMonth(AFilter);
  try
    I := 0;
    while not Q.EOF do
    begin
      if not Q.FieldByName('on_time_pct').IsNull then
        FSourceOnTime.Add(I, Q.FieldByName('on_time_pct').AsFloat, Q.FieldByName('month_label').AsString);
      FSourceFlights.AddXYList(I, [Q.FieldByName('flown').AsFloat, Q.FieldByName('cancelled').AsFloat],
        Q.FieldByName('month_label').AsString);
      Inc(I);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  // many months: labels standing up so they do not overlap
  if FSourceFlights.Count > 12 then
  begin
    FChartOnTime.BottomAxis.Marks.LabelFont.Orientation := 900;
    FChartFlights.BottomAxis.Marks.LabelFont.Orientation := 900;
  end
  else
  begin
    FChartOnTime.BottomAxis.Marks.LabelFont.Orientation := 0;
    FChartFlights.BottomAxis.Marks.LabelFont.Orientation := 0;
  end;
end;

procedure TMainForm.ShowAirlines(const AFilter: TFilter);
var
  Q: TSQLQuery;
  Leaders: array of record Name: string; Pct: Double; end;
  I: Integer;
begin
  Q := FData.Airlines(AFilter);
  try
    // the 15 with most flights (the query is ordered by flights)
    SetLength(Leaders, 0);
    while (not Q.EOF) and (Length(Leaders) < 15) do
    begin
      if not Q.FieldByName('on_time_pct').IsNull then
      begin
        SetLength(Leaders, Length(Leaders) + 1);
        Leaders[High(Leaders)].Name := Q.FieldByName('airline_name').AsString;
        Leaders[High(Leaders)].Pct := Q.FieldByName('on_time_pct').AsFloat;
      end;
      Q.Next;
    end;
    FSourceAirlines.Clear;
    // the biggest at the top: the left axis grows upwards, so add them in reverse
    for I := High(Leaders) downto 0 do
      FSourceAirlines.Add(High(Leaders) - I, Leaders[I].Pct, Leaders[I].Name);
    Q.First;
    FillGrid(FGridAirlines, Q);
  finally
    Q.Free;
  end;
end;

procedure TMainForm.ShowAirports(const AFilter: TFilter);
var
  Q: TSQLQuery;
  Lat, Lon, Pct: Double;
  HintText: string;
begin
  Q := FData.Airports(AFilter);
  try
    FSourceMap.Clear;
    while not Q.EOF do
    begin
      if not (Q.FieldByName('latitude').IsNull or Q.FieldByName('longitude').IsNull
              or Q.FieldByName('on_time_pct').IsNull) then
      begin
        Lat := Q.FieldByName('latitude').AsFloat;
        Lon := Q.FieldByName('longitude').AsFloat;
        Pct := Q.FieldByName('on_time_pct').AsFloat;
        HintText := Format('%s %s' + LineEnding + '%s / %s' + LineEnding + '%s partidas · %s %% no horário',
          [Q.FieldByName('airport_icao').AsString, Q.FieldByName('airport_name').AsString,
           Q.FieldByName('city').AsString, Q.FieldByName('state_uf').AsString,
           FormatFloat('#,##0', Q.FieldByName('departures').AsFloat, BR),
           FormatFloat('0.0', Pct, BR)]);
        FSourceMap.Add(Lon, Lat, HintText, OnTimeColor(Pct));
      end;
      Q.Next;
    end;
    Q.First;
    FillGrid(FGridAirports, Q);
  finally
    Q.Free;
  end;
end;

procedure TMainForm.ShowHours(const AFilter: TFilter);
var
  Q: TSQLQuery;
begin
  FSourceHours.Clear;
  Q := FData.ByHour(AFilter);
  try
    while not Q.EOF do
    begin
      if not Q.FieldByName('on_time_pct').IsNull then
        FSourceHours.Add(Q.FieldByName('hour_key').AsInteger, Q.FieldByName('on_time_pct').AsFloat,
          Format('%.2dh', [Q.FieldByName('hour_key').AsInteger]));
      Q.Next;
    end;
  finally
    Q.Free;
  end;

  FSourceWeekdays.Clear;
  Q := FData.ByWeekday(AFilter);
  try
    while not Q.EOF do
    begin
      if not Q.FieldByName('on_time_pct').IsNull then
        FSourceWeekdays.Add(Q.FieldByName('iso_day_of_week').AsInteger, Q.FieldByName('on_time_pct').AsFloat,
          Q.FieldByName('day_name_pt').AsString);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

initialization
  BR := DefaultFormatSettings;
  BR.DecimalSeparator := ',';
  BR.ThousandSeparator := '.';

end.
