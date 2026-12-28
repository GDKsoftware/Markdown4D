unit Markdown4D.Theme;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

interface

uses
  System.JSON,
  Markdown4D.Defines,
  Markdown4D.Extensions.Alerts,
  Markdown4D.Highlighter.Interfaces,
  Markdown4D.Layout.Defaults,
  Markdown4D.Layout.Interfaces;

type
  TMarkdownThemePreset = (Light, Dark);

  TMarkdownTheme = class
  private
    const
      MinHeadingLevel = 1;
      HeadingLevelCount = MaxHeadingLevel - MinHeadingLevel + 1;
    type
      THeadingFontArray = array[MinHeadingLevel..MaxHeadingLevel] of TMarkdownFontStyle;
      THeadingSpacingArray = array[MinHeadingLevel..MaxHeadingLevel] of Single;
      THeadingColorArray = array[MinHeadingLevel..MaxHeadingLevel] of TLayoutColor;
      TTokenColorArray = array[TSyntaxTokenKind] of TLayoutColor;
      TAlertColorArray = array[TMarkdownAlertKind] of TLayoutColor;
      TThemeData = record
        BaseFont: TMarkdownFontStyle;
        CodeFont: TMarkdownFontStyle;
        MathFont: TMarkdownFontStyle;
        HeadingFonts: THeadingFontArray;
        HeadingSpacingsAbove: THeadingSpacingArray;
        HeadingSpacingsBelow: THeadingSpacingArray;
        HeadingColors: THeadingColorArray;
        TextColor: TLayoutColor;
        BackgroundColor: TLayoutColor;
        LinkColor: TLayoutColor;
        CodeTextColor: TLayoutColor;
        CodeBackgroundColor: TLayoutColor;
        CodeSpanBackgroundColor: TLayoutColor;
        BlockQuoteBarColor: TLayoutColor;
        BlockQuoteTextColor: TLayoutColor;
        TableHeaderBackgroundColor: TLayoutColor;
        TableBorderColor: TLayoutColor;
        ThematicBreakColor: TLayoutColor;
        MathErrorColor: TLayoutColor;
        DiffInsertedBackgroundColor: TLayoutColor;
        DiffDeletedBackgroundColor: TLayoutColor;
        MarkBackgroundColor: TLayoutColor;
        AlertColors: TAlertColorArray;
        BlockSpacing: Single;
        ListIndent: Single;
        ListMarkerWidth: Single;
        BlockQuoteBarWidth: Single;
        BlockQuoteInset: Single;
        CodePadding: Single;
        TableCellPadding: Single;
        TableMinColumnWidth: Single;
        TableMaxColumnWidth: Single;
        ImagePlaceholderWidth: Single;
        ImagePlaceholderHeight: Single;
        CheckboxSize: Single;
        ThematicBreakThickness: Single;
        ThematicBreakSpacing: Single;
        ContentPadding: Single;
        ChartBackgroundColor: TLayoutColor;
        ChartGridLineColor: TLayoutColor;
        ChartTextColor: TLayoutColor;
        ChartPalette: TArray<TLayoutColor>;
        TokenColors: TTokenColorArray;
      end;
    const
      DefaultTextFamilyName = 'Segoe UI';
      DefaultCodeFamilyName = 'Consolas';
      // The generic math family; the painters resolve it to the bundled or
      // the platform's math font (see Markdown4D.Math.Font).
      DefaultMathFamilyName = MathFamilyName;
      DefaultBaseFontSize = 16.0;
      DefaultHeadingSizes: THeadingSpacingArray = (32, 28, 24, 20, 18, 16);
      // Taken from GitHub's stylesheet. The engine collapses adjacent spacings
      // to the larger one, as a browser does, so they are not added together.
      DefaultHeadingSpacingsAbove: THeadingSpacingArray = (24, 24, 24, 24, 24, 24);
      DefaultHeadingSpacingsBelow: THeadingSpacingArray = (16, 16, 16, 16, 16, 16);
      DefaultBlockSpacing = 16.0;
      DefaultListIndent = 24.0;
      DefaultListMarkerWidth = 24.0;
      DefaultBlockQuoteBarWidth = 4.0;
      DefaultBlockQuoteInset = 16.0;
      DefaultCodePadding = 8.0;
      DefaultTableCellPadding = 6.0;
      DefaultTableMinColumnWidth = 40.0;
      // Zero disables the per-column cap; the table is bounded by the available width.
      DefaultTableMaxColumnWidth = 0.0;
      DefaultImagePlaceholderWidth = 120.0;
      DefaultImagePlaceholderHeight = 90.0;
      DefaultCheckboxSize = 16.0;
      DefaultThematicBreakThickness = 2.0;
      DefaultThematicBreakSpacing = 24.0;
      DefaultContentPadding = 16.0;
      LightInkColor = $FF1F2328;
      LightBackgroundColor = $FFFFFFFF;
      LightSurfaceColor = $FFF6F8FA;
      LightBorderColor = $FFD0D7DE;
      LightMathErrorColor = $FFCF222E;
      DarkInkColor = $FFE6EDF3;
      DarkBackgroundColor = $FF0D1117;
      DarkSurfaceColor = $FF161B22;
      DarkBorderColor = $FF3D444D;
      DarkMathErrorColor = $FFFF7B72;
      LightChartPaletteColors: array[0..7] of TLayoutColor = ($FF4E79A7, $FFF28E2B, $FFE15759, $FF76B7B2, $FF59A14F,
        $FFEDC948, $FFB07AA1, $FFFF9DA7);
      DarkChartPaletteColors: array[0..7] of TLayoutColor = ($FF6FA8DC, $FFF6B26B, $FFE06666, $FF76D7C4, $FF93C47D,
        $FFFFD966, $FFC27BA0, $FFF4A7B9);
      LightTokenColors: TTokenColorArray = ($FF1F2328, $FFCF222E, $FF0A3069, $FF0550AE, $FF59636E, $FF8250DF,
        $FF953800, $FF0550AE, $FF116329, $FF0550AE, $FF0A3069, $FF6639BA, $FF57606A, $FF116329, $FF82071E);
      DarkTokenColors: TTokenColorArray = ($FFE6EDF3, $FFFF7B72, $FFA5D6FF, $FF79C0FF, $FF8B949E, $FFD2A8FF,
        $FFFFA657, $FF79C0FF, $FF7EE787, $FF79C0FF, $FFA5D6FF, $FFD2A8FF, $FF8B949E, $FFAFF5B4, $FFFFDCD7);
      TokenColorCount = Ord(High(TSyntaxTokenKind)) + 1;
      LegacyTokenColorCount = Ord(TSyntaxTokenKind.CDataSection) + 1;
      ArrayCountMessage = 'Theme JSON array "%s" must contain %d entries';
      TokenColorCountMessage = 'Theme JSON array "%s" must contain %d entries, or %d from an earlier version';
      AnyEntryCount = -1;
      // Rec. 601 luma weights; a background below half brightness counts as dark.
      RedWeight = 0.299;
      GreenWeight = 0.587;
      BlueWeight = 0.114;
      DarkLuminanceThreshold = 128;
      LightDiffInsertedBackgroundColor = $FFDAFBE1;
      LightDiffDeletedBackgroundColor = $FFFFEBE9;
      DarkDiffInsertedBackgroundColor = $262EA043;
      DarkDiffDeletedBackgroundColor = $26F85149;
      LightMarkBackgroundColor = $FFFFF8C5;
      DarkMarkBackgroundColor = $26BB8009;
      LightAlertColors: TAlertColorArray = ($FF0969DA, $FF1A7F37, $FF8250DF, $FF9A6700, $FFCF222E);
      DarkAlertColors: TAlertColorArray = ($FF4493F8, $FF3FB950, $FFAB7DF8, $FFD29922, $FFF85149);
      AlertColorCount = Ord(High(TMarkdownAlertKind)) + 1;
      BaseFontKey = 'baseFont';
      CodeFontKey = 'codeFont';
      MathFontKey = 'mathFont';
      MathErrorColorKey = 'mathErrorColor';
      DiffInsertedBackgroundColorKey = 'diffInsertedBackgroundColor';
      DiffDeletedBackgroundColorKey = 'diffDeletedBackgroundColor';
      MarkBackgroundColorKey = 'markBackgroundColor';
      AlertColorsKey = 'alertColors';
      HeadingFontsKey = 'headingFonts';
      HeadingSpacingsAboveKey = 'headingSpacingsAbove';
      HeadingSpacingsBelowKey = 'headingSpacingsBelow';
      HeadingColorsKey = 'headingColors';
      TextColorKey = 'textColor';
      BackgroundColorKey = 'backgroundColor';
      LinkColorKey = 'linkColor';
      CodeTextColorKey = 'codeTextColor';
      CodeBackgroundColorKey = 'codeBackgroundColor';
      CodeSpanBackgroundColorKey = 'codeSpanBackground';
      BlockQuoteBarColorKey = 'blockQuoteBarColor';
      BlockQuoteTextColorKey = 'blockQuoteTextColor';
      TableHeaderBackgroundColorKey = 'tableHeaderBackgroundColor';
      TableBorderColorKey = 'tableBorderColor';
      ThematicBreakColorKey = 'thematicBreakColor';
      BlockSpacingKey = 'blockSpacing';
      ListIndentKey = 'listIndent';
      ListMarkerWidthKey = 'listMarkerWidth';
      BlockQuoteBarWidthKey = 'blockQuoteBarWidth';
      BlockQuoteInsetKey = 'blockQuoteInset';
      CodePaddingKey = 'codePadding';
      TableCellPaddingKey = 'tableCellPadding';
      TableMinColumnWidthKey = 'tableMinColumnWidth';
      TableMaxColumnWidthKey = 'tableMaxColumnWidth';
      ImagePlaceholderWidthKey = 'imagePlaceholderWidth';
      ImagePlaceholderHeightKey = 'imagePlaceholderHeight';
      CheckboxSizeKey = 'checkboxSize';
      ThematicBreakThicknessKey = 'thematicBreakThickness';
      ThematicBreakSpacingKey = 'thematicBreakSpacing';
      ContentPaddingKey = 'contentPadding';
      ChartBackgroundColorKey = 'chartBackgroundColor';
      ChartGridLineColorKey = 'chartGridLineColor';
      ChartTextColorKey = 'chartTextColor';
      ChartPaletteKey = 'chartPalette';
      CodeTokenColorsKey = 'codeTokenColors';
      FamilyNameKey = 'familyName';
      FontSizeKey = 'size';
      BoldKey = 'bold';
      ItalicKey = 'italic';
      UnderlineKey = 'underline';
      StrikeoutKey = 'strikeout';
    var
      FBaseFont: TMarkdownFontStyle;
      FCodeFont: TMarkdownFontStyle;
      FMathFont: TMarkdownFontStyle;
      FHeadingFonts: THeadingFontArray;
      FHeadingSpacingsAbove: THeadingSpacingArray;
      FHeadingSpacingsBelow: THeadingSpacingArray;
      FHeadingColors: THeadingColorArray;
      FTextColor: TLayoutColor;
      FBackgroundColor: TLayoutColor;
      FLinkColor: TLayoutColor;
      FCodeTextColor: TLayoutColor;
      FCodeBackgroundColor: TLayoutColor;
      FCodeSpanBackgroundColor: TLayoutColor;
      FBlockQuoteBarColor: TLayoutColor;
      FBlockQuoteTextColor: TLayoutColor;
      FTableHeaderBackgroundColor: TLayoutColor;
      FTableBorderColor: TLayoutColor;
      FThematicBreakColor: TLayoutColor;
      FMathErrorColor: TLayoutColor;
      FDiffInsertedBackgroundColor: TLayoutColor;
      FDiffDeletedBackgroundColor: TLayoutColor;
      FMarkBackgroundColor: TLayoutColor;
      FAlertColors: TAlertColorArray;
      FBlockSpacing: Single;
      FListIndent: Single;
      FListMarkerWidth: Single;
      FBlockQuoteBarWidth: Single;
      FBlockQuoteInset: Single;
      FCodePadding: Single;
      FTableCellPadding: Single;
      FTableMinColumnWidth: Single;
      FTableMaxColumnWidth: Single;
      FImagePlaceholderWidth: Single;
      FImagePlaceholderHeight: Single;
      FCheckboxSize: Single;
      FThematicBreakThickness: Single;
      FThematicBreakSpacing: Single;
      FContentPadding: Single;
      FChartBackgroundColor: TLayoutColor;
      FChartGridLineColor: TLayoutColor;
      FChartTextColor: TLayoutColor;
      FChartPalette: TArray<TLayoutColor>;
      FTokenColors: TTokenColorArray;
    class function PaletteFrom(const Colors: array of TLayoutColor): TArray<TLayoutColor>;
    class function ScaledFont(const Font: TMarkdownFontStyle; const Factor: Single): TMarkdownFontStyle; static;
    procedure ScaleBy(const Factor: Single);
    function HeadingFontsToJson: TJSONArray;
    class function SpacingsToJson(const Spacings: THeadingSpacingArray): TJSONArray;
    class function ColorsToJson(const Colors: array of TLayoutColor): TJSONArray;
    class function FontToJson(const Font: TMarkdownFontStyle): TJSONObject;
    class procedure AddColorPair(const Root: TJSONObject; const Name: string; const Value: TLayoutColor);
    class procedure AddSinglePair(const Root: TJSONObject; const Name: string; const Value: Single);
    class function ReadThemeData(const Root: TJSONObject): TThemeData;
    procedure ApplyThemeData(const Data: TThemeData);
    class function ReadHeadingFonts(const Root: TJSONObject): THeadingFontArray;
    class function ReadSpacings(const Root: TJSONObject; const Name: string): THeadingSpacingArray;
    class function ReadHeadingColors(const Root: TJSONObject; const Defaults: THeadingColorArray): THeadingColorArray;
    class function ReadPalette(const Root: TJSONObject): TArray<TLayoutColor>;
    class function PresetMatching(const BackgroundColor: TLayoutColor): TMarkdownThemePreset;
    class function ReadTokenColors(const Root: TJSONObject; const Defaults: TTokenColorArray): TTokenColorArray;
    class function ReadAlertColors(const Root: TJSONObject; const Defaults: TAlertColorArray): TAlertColorArray;
    class function JsonToFont(const Value: TJSONValue; const Name: string): TMarkdownFontStyle;
    class function ReadFontOrDefault(const Root: TJSONObject; const Name: string;
      const Default: TMarkdownFontStyle): TMarkdownFontStyle;
    class function ReadColor(const Root: TJSONObject; const Name: string): TLayoutColor;
    class function ReadColorOrDefault(const Root: TJSONObject; const Name: string;
      const Default: TLayoutColor): TLayoutColor;
    class function ReadSingle(const Root: TJSONObject; const Name: string): Single;
    class function RequireArray(const Root: TJSONObject; const Name: string; const ExpectedCount: Integer): TJSONArray;
    class function RequireValue(const Root: TJSONObject; const Name: string): TJSONValue;
    class function RequireNumber(const Value: TJSONValue; const Name: string): TJSONNumber;
    class function RequireString(const Value: TJSONValue; const Name: string): TJSONString;
    class function RequireBool(const Value: TJSONValue; const Name: string): TJSONBool;
    class function RequireObject(const Value: TJSONValue; const Name: string): TJSONObject;
    class function RequireArrayValue(const Value: TJSONValue; const Name: string): TJSONArray;
    function GetHeadingFont(const Level: Integer): TMarkdownFontStyle;
    procedure SetHeadingFont(const Level: Integer; const Value: TMarkdownFontStyle);
    function GetHeadingSpacingAbove(const Level: Integer): Single;
    procedure SetHeadingSpacingAbove(const Level: Integer; const Value: Single);
    function GetHeadingSpacingBelow(const Level: Integer): Single;
    procedure SetHeadingSpacingBelow(const Level: Integer; const Value: Single);
    function GetHeadingColor(const Level: Integer): TLayoutColor;
    procedure SetHeadingColor(const Level: Integer; const Value: TLayoutColor);
    procedure ValidateHeadingLevel(const Level: Integer);
    function GetTokenColor(const Kind: TSyntaxTokenKind): TLayoutColor;
    procedure SetTokenColor(const Kind: TSyntaxTokenKind; const Value: TLayoutColor);
    function GetAlertColor(const Kind: TMarkdownAlertKind): TLayoutColor;
    procedure SetAlertColor(const Kind: TMarkdownAlertKind; const Value: TLayoutColor);

  public
    const
      // The value of a heading level without a colour of its own: the heading
      // takes the colour of the text around it, also inside a block quote.
      InheritedColor = TLayoutColor(0);

    class function CreateLight: TMarkdownTheme;
    class function CreateDark: TMarkdownTheme;
    class function CreatePreset(const Preset: TMarkdownThemePreset): TMarkdownTheme;
    constructor Create;
    // A copy with every font and every length multiplied by Factor, for a
    // zoomed view; the colours stay. The caller owns the copy.
    function Scaled(const Factor: Single): TMarkdownTheme;
    // A copy for paper, which is white: a theme with a dark background gives
    // way to the light preset, any other keeps its fonts and colours. The
    // content padding is dropped, because the margins of the page take its
    // place. The caller owns the copy.
    function ForPrinting: TMarkdownTheme;
    function SaveToJson: string;
    procedure LoadFromJson(const Json: string);
    property BaseFont: TMarkdownFontStyle read FBaseFont write FBaseFont;
    property CodeFont: TMarkdownFontStyle read FCodeFont write FCodeFont;
    // Family and size of formulas; bold and italic are set per symbol by the
    // formula layouter. Inline formulas take the size of the surrounding text.
    property MathFont: TMarkdownFontStyle read FMathFont write FMathFont;
    property HeadingFonts[const Level: Integer]: TMarkdownFontStyle read GetHeadingFont write SetHeadingFont;
    property HeadingSpacingAbove[const Level: Integer]: Single read GetHeadingSpacingAbove write SetHeadingSpacingAbove;
    property HeadingSpacingBelow[const Level: Integer]: Single read GetHeadingSpacingBelow write SetHeadingSpacingBelow;
    // InheritedColor unless set. Links and code spans in a heading keep their own colour.
    property HeadingColors[const Level: Integer]: TLayoutColor read GetHeadingColor write SetHeadingColor;
    property TextColor: TLayoutColor read FTextColor write FTextColor;
    property BackgroundColor: TLayoutColor read FBackgroundColor write FBackgroundColor;
    property LinkColor: TLayoutColor read FLinkColor write FLinkColor;
    property CodeTextColor: TLayoutColor read FCodeTextColor write FCodeTextColor;
    property CodeBackgroundColor: TLayoutColor read FCodeBackgroundColor write FCodeBackgroundColor;
    property CodeSpanBackgroundColor: TLayoutColor read FCodeSpanBackgroundColor write FCodeSpanBackgroundColor;
    property BlockQuoteBarColor: TLayoutColor read FBlockQuoteBarColor write FBlockQuoteBarColor;
    property BlockQuoteTextColor: TLayoutColor read FBlockQuoteTextColor write FBlockQuoteTextColor;
    property TableHeaderBackgroundColor: TLayoutColor read FTableHeaderBackgroundColor write FTableHeaderBackgroundColor;
    property TableBorderColor: TLayoutColor read FTableBorderColor write FTableBorderColor;
    property ThematicBreakColor: TLayoutColor read FThematicBreakColor write FThematicBreakColor;
    // Unknown LaTeX commands are drawn by name in this colour.
    property MathErrorColor: TLayoutColor read FMathErrorColor write FMathErrorColor;
    // The line backgrounds behind added and removed lines in a diff code block.
    property DiffInsertedBackgroundColor: TLayoutColor read FDiffInsertedBackgroundColor
      write FDiffInsertedBackgroundColor;
    property DiffDeletedBackgroundColor: TLayoutColor read FDiffDeletedBackgroundColor
      write FDiffDeletedBackgroundColor;
    // The highlight behind text in a <mark> tag.
    property MarkBackgroundColor: TLayoutColor read FMarkBackgroundColor write FMarkBackgroundColor;
    // The bar, icon and title colour of each kind of alert.
    property AlertColors[const Kind: TMarkdownAlertKind]: TLayoutColor read GetAlertColor write SetAlertColor;
    property BlockSpacing: Single read FBlockSpacing write FBlockSpacing;
    property ListIndent: Single read FListIndent write FListIndent;
    property ListMarkerWidth: Single read FListMarkerWidth write FListMarkerWidth;
    property BlockQuoteBarWidth: Single read FBlockQuoteBarWidth write FBlockQuoteBarWidth;
    property BlockQuoteInset: Single read FBlockQuoteInset write FBlockQuoteInset;
    property CodePadding: Single read FCodePadding write FCodePadding;
    property TableCellPadding: Single read FTableCellPadding write FTableCellPadding;
    property TableMinColumnWidth: Single read FTableMinColumnWidth write FTableMinColumnWidth;
    property TableMaxColumnWidth: Single read FTableMaxColumnWidth write FTableMaxColumnWidth;
    property ImagePlaceholderWidth: Single read FImagePlaceholderWidth write FImagePlaceholderWidth;
    property ImagePlaceholderHeight: Single read FImagePlaceholderHeight write FImagePlaceholderHeight;
    property CheckboxSize: Single read FCheckboxSize write FCheckboxSize;
    property ThematicBreakThickness: Single read FThematicBreakThickness write FThematicBreakThickness;
    property ThematicBreakSpacing: Single read FThematicBreakSpacing write FThematicBreakSpacing;
    property ContentPadding: Single read FContentPadding write FContentPadding;
    property ChartBackgroundColor: TLayoutColor read FChartBackgroundColor write FChartBackgroundColor;
    property ChartGridLineColor: TLayoutColor read FChartGridLineColor write FChartGridLineColor;
    property ChartTextColor: TLayoutColor read FChartTextColor write FChartTextColor;
    property ChartPalette: TArray<TLayoutColor> read FChartPalette write FChartPalette;
    property TokenColors[const Kind: TSyntaxTokenKind]: TLayoutColor read GetTokenColor write SetTokenColor;
  end;

implementation

uses
  System.Generics.Collections;

class function TMarkdownTheme.CreateLight: TMarkdownTheme;
begin
  Result := TMarkdownTheme.Create;
end;

class function TMarkdownTheme.CreatePreset(const Preset: TMarkdownThemePreset): TMarkdownTheme;
begin
  case Preset of
    TMarkdownThemePreset.Dark:
      Result := CreateDark;
  else
    Result := CreateLight;
  end;
end;

class function TMarkdownTheme.CreateDark: TMarkdownTheme;
begin
  Result := TMarkdownTheme.Create;

  Result.FTextColor := DarkInkColor;
  Result.FBackgroundColor := DarkBackgroundColor;
  Result.FLinkColor := $FF4493F8;
  Result.FCodeTextColor := DarkInkColor;
  Result.FCodeBackgroundColor := DarkSurfaceColor;
  Result.FCodeSpanBackgroundColor := DarkSurfaceColor;
  Result.FBlockQuoteBarColor := DarkBorderColor;
  Result.FBlockQuoteTextColor := $FF9198A1;
  Result.FTableHeaderBackgroundColor := DarkSurfaceColor;
  Result.FTableBorderColor := DarkBorderColor;
  Result.FThematicBreakColor := DarkBorderColor;
  Result.FMathErrorColor := DarkMathErrorColor;
  Result.FDiffInsertedBackgroundColor := DarkDiffInsertedBackgroundColor;
  Result.FDiffDeletedBackgroundColor := DarkDiffDeletedBackgroundColor;
  Result.FMarkBackgroundColor := DarkMarkBackgroundColor;
  Result.FAlertColors := DarkAlertColors;
  Result.FChartBackgroundColor := DarkBackgroundColor;
  Result.FChartGridLineColor := $FF30363D;
  Result.FChartTextColor := $FFC9D1D9;
  Result.FChartPalette := PaletteFrom(DarkChartPaletteColors);
  Result.FTokenColors := DarkTokenColors;
end;

constructor TMarkdownTheme.Create;
begin
  inherited Create;

  FBaseFont := TMarkdownFontStyle.Create(DefaultTextFamilyName, DefaultBaseFontSize);
  FCodeFont := TMarkdownFontStyle.Create(DefaultCodeFamilyName, DefaultBaseFontSize);
  FMathFont := TMarkdownFontStyle.Create(DefaultMathFamilyName, DefaultBaseFontSize);

  for var Level := MinHeadingLevel to MaxHeadingLevel do
  begin
    FHeadingFonts[Level] := TMarkdownFontStyle.Create(DefaultTextFamilyName, DefaultHeadingSizes[Level], True);
    FHeadingSpacingsAbove[Level] := DefaultHeadingSpacingsAbove[Level];
    FHeadingSpacingsBelow[Level] := DefaultHeadingSpacingsBelow[Level];
    FHeadingColors[Level] := InheritedColor;
  end;

  FBlockSpacing := DefaultBlockSpacing;
  FListIndent := DefaultListIndent;
  FListMarkerWidth := DefaultListMarkerWidth;
  FBlockQuoteBarWidth := DefaultBlockQuoteBarWidth;
  FBlockQuoteInset := DefaultBlockQuoteInset;
  FCodePadding := DefaultCodePadding;
  FTableCellPadding := DefaultTableCellPadding;
  FTableMinColumnWidth := DefaultTableMinColumnWidth;
  FTableMaxColumnWidth := DefaultTableMaxColumnWidth;
  FImagePlaceholderWidth := DefaultImagePlaceholderWidth;
  FImagePlaceholderHeight := DefaultImagePlaceholderHeight;
  FCheckboxSize := DefaultCheckboxSize;
  FThematicBreakThickness := DefaultThematicBreakThickness;
  FThematicBreakSpacing := DefaultThematicBreakSpacing;
  FContentPadding := DefaultContentPadding;

  FTextColor := LightInkColor;
  FBackgroundColor := LightBackgroundColor;
  FLinkColor := $FF0969DA;
  FCodeTextColor := LightInkColor;
  FCodeBackgroundColor := LightSurfaceColor;
  FCodeSpanBackgroundColor := LightSurfaceColor;
  FBlockQuoteBarColor := LightBorderColor;
  FBlockQuoteTextColor := $FF59636E;
  FTableHeaderBackgroundColor := LightSurfaceColor;
  FTableBorderColor := LightBorderColor;
  FThematicBreakColor := LightBorderColor;
  FMathErrorColor := LightMathErrorColor;
  FDiffInsertedBackgroundColor := LightDiffInsertedBackgroundColor;
  FDiffDeletedBackgroundColor := LightDiffDeletedBackgroundColor;
  FMarkBackgroundColor := LightMarkBackgroundColor;
  FAlertColors := LightAlertColors;
  FChartBackgroundColor := LightBackgroundColor;
  FChartGridLineColor := $FFE5E7EB;
  FChartTextColor := $FF374151;
  FChartPalette := PaletteFrom(LightChartPaletteColors);
  FTokenColors := LightTokenColors;
end;

class function TMarkdownTheme.PaletteFrom(const Colors: array of TLayoutColor): TArray<TLayoutColor>;
begin
  SetLength(Result, Length(Colors));

  for var Index := 0 to High(Colors) do
  begin
    Result[Index] := Colors[Index];
  end;
end;

function TMarkdownTheme.Scaled(const Factor: Single): TMarkdownTheme;
begin
  Result := TMarkdownTheme.Create;
  try
    Result.LoadFromJson(SaveToJson);
    Result.ScaleBy(Factor);
  except
    Result.Free;
    raise;
  end;
end;

function TMarkdownTheme.ForPrinting: TMarkdownTheme;
begin
  const IsDark = (PresetMatching(FBackgroundColor) = TMarkdownThemePreset.Dark);
  if IsDark then
    Result := CreateLight
  else
    Result := Scaled(1.0);

  Result.ContentPadding := 0;
end;

procedure TMarkdownTheme.ScaleBy(const Factor: Single);
begin
  FBaseFont := ScaledFont(FBaseFont, Factor);
  FCodeFont := ScaledFont(FCodeFont, Factor);
  FMathFont := ScaledFont(FMathFont, Factor);

  for var Level := MinHeadingLevel to MaxHeadingLevel do
  begin
    FHeadingFonts[Level]         := ScaledFont(FHeadingFonts[Level], Factor);
    FHeadingSpacingsAbove[Level] := FHeadingSpacingsAbove[Level] * Factor;
    FHeadingSpacingsBelow[Level] := FHeadingSpacingsBelow[Level] * Factor;
  end;

  FBlockSpacing           := FBlockSpacing * Factor;
  FListIndent             := FListIndent * Factor;
  FListMarkerWidth        := FListMarkerWidth * Factor;
  FBlockQuoteBarWidth     := FBlockQuoteBarWidth * Factor;
  FBlockQuoteInset        := FBlockQuoteInset * Factor;
  FCodePadding            := FCodePadding * Factor;
  FTableCellPadding       := FTableCellPadding * Factor;
  FTableMinColumnWidth    := FTableMinColumnWidth * Factor;
  FTableMaxColumnWidth    := FTableMaxColumnWidth * Factor;
  FImagePlaceholderWidth  := FImagePlaceholderWidth * Factor;
  FImagePlaceholderHeight := FImagePlaceholderHeight * Factor;
  FCheckboxSize           := FCheckboxSize * Factor;
  FThematicBreakThickness := FThematicBreakThickness * Factor;
  FThematicBreakSpacing   := FThematicBreakSpacing * Factor;
  FContentPadding         := FContentPadding * Factor;
end;

class function TMarkdownTheme.ScaledFont(const Font: TMarkdownFontStyle; const Factor: Single): TMarkdownFontStyle;
begin
  Result := Font;
  Result.Size := Font.Size * Factor;
end;

function TMarkdownTheme.SaveToJson: string;
begin
  const Root = TJSONObject.Create;
  try
    Root.AddPair(BaseFontKey, FontToJson(FBaseFont));
    Root.AddPair(CodeFontKey, FontToJson(FCodeFont));
    Root.AddPair(MathFontKey, FontToJson(FMathFont));
    Root.AddPair(HeadingFontsKey, HeadingFontsToJson);
    Root.AddPair(HeadingSpacingsAboveKey, SpacingsToJson(FHeadingSpacingsAbove));
    Root.AddPair(HeadingSpacingsBelowKey, SpacingsToJson(FHeadingSpacingsBelow));
    Root.AddPair(HeadingColorsKey, ColorsToJson(FHeadingColors));

    AddColorPair(Root, TextColorKey, FTextColor);
    AddColorPair(Root, BackgroundColorKey, FBackgroundColor);
    AddColorPair(Root, LinkColorKey, FLinkColor);
    AddColorPair(Root, CodeTextColorKey, FCodeTextColor);
    AddColorPair(Root, CodeBackgroundColorKey, FCodeBackgroundColor);
    AddColorPair(Root, CodeSpanBackgroundColorKey, FCodeSpanBackgroundColor);
    AddColorPair(Root, BlockQuoteBarColorKey, FBlockQuoteBarColor);
    AddColorPair(Root, BlockQuoteTextColorKey, FBlockQuoteTextColor);
    AddColorPair(Root, TableHeaderBackgroundColorKey, FTableHeaderBackgroundColor);
    AddColorPair(Root, TableBorderColorKey, FTableBorderColor);
    AddColorPair(Root, ThematicBreakColorKey, FThematicBreakColor);
    AddColorPair(Root, MathErrorColorKey, FMathErrorColor);
    AddColorPair(Root, DiffInsertedBackgroundColorKey, FDiffInsertedBackgroundColor);
    AddColorPair(Root, DiffDeletedBackgroundColorKey, FDiffDeletedBackgroundColor);
    AddColorPair(Root, MarkBackgroundColorKey, FMarkBackgroundColor);
    Root.AddPair(AlertColorsKey, ColorsToJson(FAlertColors));

    AddSinglePair(Root, BlockSpacingKey, FBlockSpacing);
    AddSinglePair(Root, ListIndentKey, FListIndent);
    AddSinglePair(Root, ListMarkerWidthKey, FListMarkerWidth);
    AddSinglePair(Root, BlockQuoteBarWidthKey, FBlockQuoteBarWidth);
    AddSinglePair(Root, BlockQuoteInsetKey, FBlockQuoteInset);
    AddSinglePair(Root, CodePaddingKey, FCodePadding);
    AddSinglePair(Root, TableCellPaddingKey, FTableCellPadding);
    AddSinglePair(Root, TableMinColumnWidthKey, FTableMinColumnWidth);
    AddSinglePair(Root, TableMaxColumnWidthKey, FTableMaxColumnWidth);
    AddSinglePair(Root, ImagePlaceholderWidthKey, FImagePlaceholderWidth);
    AddSinglePair(Root, ImagePlaceholderHeightKey, FImagePlaceholderHeight);
    AddSinglePair(Root, CheckboxSizeKey, FCheckboxSize);
    AddSinglePair(Root, ThematicBreakThicknessKey, FThematicBreakThickness);
    AddSinglePair(Root, ThematicBreakSpacingKey, FThematicBreakSpacing);
    AddSinglePair(Root, ContentPaddingKey, FContentPadding);

    AddColorPair(Root, ChartBackgroundColorKey, FChartBackgroundColor);
    AddColorPair(Root, ChartGridLineColorKey, FChartGridLineColor);
    AddColorPair(Root, ChartTextColorKey, FChartTextColor);
    Root.AddPair(ChartPaletteKey, ColorsToJson(FChartPalette));
    Root.AddPair(CodeTokenColorsKey, ColorsToJson(FTokenColors));

    Result := Root.ToJSON;
  finally
    Root.Free;
  end;
end;

function TMarkdownTheme.HeadingFontsToJson: TJSONArray;
begin
  Result := TJSONArray.Create;

  for var Level := MinHeadingLevel to MaxHeadingLevel do
  begin
    Result.AddElement(FontToJson(FHeadingFonts[Level]));
  end;
end;

class function TMarkdownTheme.SpacingsToJson(const Spacings: THeadingSpacingArray): TJSONArray;
begin
  Result := TJSONArray.Create;

  for var Level := MinHeadingLevel to MaxHeadingLevel do
  begin
    Result.AddElement(TJSONNumber.Create(Double(Spacings[Level])));
  end;
end;

class function TMarkdownTheme.ColorsToJson(const Colors: array of TLayoutColor): TJSONArray;
begin
  Result := TJSONArray.Create;

  for var Color in Colors do
  begin
    const Number = TJSONNumber.Create(Int64(Color));
    Result.AddElement(Number);
  end;
end;

class function TMarkdownTheme.FontToJson(const Font: TMarkdownFontStyle): TJSONObject;
begin
  Result := TJSONObject.Create;

  Result.AddPair(FamilyNameKey, Font.FamilyName);
  Result.AddPair(FontSizeKey, TJSONNumber.Create(Double(Font.Size)));
  Result.AddPair(BoldKey, TJSONBool.Create(Font.Bold));
  Result.AddPair(ItalicKey, TJSONBool.Create(Font.Italic));
  Result.AddPair(UnderlineKey, TJSONBool.Create(Font.Underline));
  Result.AddPair(StrikeoutKey, TJSONBool.Create(Font.Strikeout));
end;

class procedure TMarkdownTheme.AddColorPair(const Root: TJSONObject; const Name: string; const Value: TLayoutColor);
begin
  Root.AddPair(Name, TJSONNumber.Create(Int64(Value)));
end;

class procedure TMarkdownTheme.AddSinglePair(const Root: TJSONObject; const Name: string; const Value: Single);
begin
  Root.AddPair(Name, TJSONNumber.Create(Double(Value)));
end;

procedure TMarkdownTheme.LoadFromJson(const Json: string);
begin
  const Parsed = TJSONObject.ParseJSONValue(Json);
  if Parsed = nil then
    raise EMarkdownError.Create('Theme JSON could not be parsed');

  try
    const HasRootObject = (Parsed is TJSONObject);
    if not HasRootObject then
      raise EMarkdownError.Create('Theme JSON must contain a single object');

    const Root = TJSONObject(Parsed);
    const Data = ReadThemeData(Root);
    ApplyThemeData(Data);
  finally
    Parsed.Free;
  end;
end;

class function TMarkdownTheme.ReadThemeData(const Root: TJSONObject): TThemeData;
begin
  Result := Default(TThemeData);

  Result.BaseFont := JsonToFont(RequireValue(Root, BaseFontKey), BaseFontKey);
  Result.CodeFont := JsonToFont(RequireValue(Root, CodeFontKey), CodeFontKey);
  // Math keys arrived after 2.1, so a theme saved before then still loads.
  Result.MathFont := ReadFontOrDefault(Root, MathFontKey,
    TMarkdownFontStyle.Create(DefaultMathFamilyName, DefaultBaseFontSize));
  Result.HeadingFonts := ReadHeadingFonts(Root);
  Result.HeadingSpacingsAbove := ReadSpacings(Root, HeadingSpacingsAboveKey);
  Result.HeadingSpacingsBelow := ReadSpacings(Root, HeadingSpacingsBelowKey);

  Result.TextColor := ReadColor(Root, TextColorKey);
  Result.BackgroundColor := ReadColor(Root, BackgroundColorKey);
  Result.LinkColor := ReadColor(Root, LinkColorKey);
  Result.CodeTextColor := ReadColor(Root, CodeTextColorKey);
  Result.CodeBackgroundColor := ReadColor(Root, CodeBackgroundColorKey);
  Result.CodeSpanBackgroundColor := ReadColor(Root, CodeSpanBackgroundColorKey);
  Result.BlockQuoteBarColor := ReadColor(Root, BlockQuoteBarColorKey);
  Result.BlockQuoteTextColor := ReadColor(Root, BlockQuoteTextColorKey);
  Result.TableHeaderBackgroundColor := ReadColor(Root, TableHeaderBackgroundColorKey);
  Result.TableBorderColor := ReadColor(Root, TableBorderColorKey);
  Result.ThematicBreakColor := ReadColor(Root, ThematicBreakColorKey);

  Result.BlockSpacing := ReadSingle(Root, BlockSpacingKey);
  Result.ListIndent := ReadSingle(Root, ListIndentKey);
  Result.ListMarkerWidth := ReadSingle(Root, ListMarkerWidthKey);
  Result.BlockQuoteBarWidth := ReadSingle(Root, BlockQuoteBarWidthKey);
  Result.BlockQuoteInset := ReadSingle(Root, BlockQuoteInsetKey);
  Result.CodePadding := ReadSingle(Root, CodePaddingKey);
  Result.TableCellPadding := ReadSingle(Root, TableCellPaddingKey);
  Result.TableMinColumnWidth := ReadSingle(Root, TableMinColumnWidthKey);
  Result.TableMaxColumnWidth := ReadSingle(Root, TableMaxColumnWidthKey);
  Result.ImagePlaceholderWidth := ReadSingle(Root, ImagePlaceholderWidthKey);
  Result.ImagePlaceholderHeight := ReadSingle(Root, ImagePlaceholderHeightKey);
  Result.CheckboxSize := ReadSingle(Root, CheckboxSizeKey);
  Result.ThematicBreakThickness := ReadSingle(Root, ThematicBreakThicknessKey);
  Result.ThematicBreakSpacing := ReadSingle(Root, ThematicBreakSpacingKey);
  Result.ContentPadding := ReadSingle(Root, ContentPaddingKey);

  Result.ChartBackgroundColor := ReadColor(Root, ChartBackgroundColorKey);
  Result.ChartGridLineColor := ReadColor(Root, ChartGridLineColorKey);
  Result.ChartTextColor := ReadColor(Root, ChartTextColorKey);
  Result.ChartPalette := ReadPalette(Root);

  // A theme saved by an earlier version may lack the colours added since. They
  // come from the preset its background matches, so a dark theme does not end
  // up with light line backgrounds.
  const Preset = PresetMatching(Result.BackgroundColor);
  const Defaults = CreatePreset(Preset);
  try
    Result.MathErrorColor := ReadColorOrDefault(Root, MathErrorColorKey, Defaults.FMathErrorColor);
    Result.HeadingColors := ReadHeadingColors(Root, Defaults.FHeadingColors);
    Result.TokenColors := ReadTokenColors(Root, Defaults.FTokenColors);
    Result.DiffInsertedBackgroundColor := ReadColorOrDefault(Root, DiffInsertedBackgroundColorKey,
      Defaults.FDiffInsertedBackgroundColor);
    Result.DiffDeletedBackgroundColor := ReadColorOrDefault(Root, DiffDeletedBackgroundColorKey,
      Defaults.FDiffDeletedBackgroundColor);
    Result.MarkBackgroundColor := ReadColorOrDefault(Root, MarkBackgroundColorKey, Defaults.FMarkBackgroundColor);
    Result.AlertColors := ReadAlertColors(Root, Defaults.FAlertColors);
  finally
    Defaults.Free;
  end;
end;

class function TMarkdownTheme.PresetMatching(const BackgroundColor: TLayoutColor): TMarkdownThemePreset;
begin
  const Red = (BackgroundColor shr 16) and $FF;
  const Green = (BackgroundColor shr 8) and $FF;
  const Blue = BackgroundColor and $FF;
  const Luminance = (RedWeight * Red) + (GreenWeight * Green) + (BlueWeight * Blue);

  const IsDark = (Luminance < DarkLuminanceThreshold);
  if IsDark then
    Result := TMarkdownThemePreset.Dark
  else
    Result := TMarkdownThemePreset.Light;
end;

procedure TMarkdownTheme.ApplyThemeData(const Data: TThemeData);
begin
  FBaseFont := Data.BaseFont;
  FCodeFont := Data.CodeFont;
  FMathFont := Data.MathFont;
  FHeadingFonts := Data.HeadingFonts;
  FHeadingSpacingsAbove := Data.HeadingSpacingsAbove;
  FHeadingSpacingsBelow := Data.HeadingSpacingsBelow;
  FHeadingColors := Data.HeadingColors;

  FTextColor := Data.TextColor;
  FBackgroundColor := Data.BackgroundColor;
  FLinkColor := Data.LinkColor;
  FCodeTextColor := Data.CodeTextColor;
  FCodeBackgroundColor := Data.CodeBackgroundColor;
  FCodeSpanBackgroundColor := Data.CodeSpanBackgroundColor;
  FBlockQuoteBarColor := Data.BlockQuoteBarColor;
  FBlockQuoteTextColor := Data.BlockQuoteTextColor;
  FTableHeaderBackgroundColor := Data.TableHeaderBackgroundColor;
  FTableBorderColor := Data.TableBorderColor;
  FThematicBreakColor := Data.ThematicBreakColor;
  FMathErrorColor := Data.MathErrorColor;
  FDiffInsertedBackgroundColor := Data.DiffInsertedBackgroundColor;
  FDiffDeletedBackgroundColor := Data.DiffDeletedBackgroundColor;
  FMarkBackgroundColor := Data.MarkBackgroundColor;
  FAlertColors := Data.AlertColors;

  FBlockSpacing := Data.BlockSpacing;
  FListIndent := Data.ListIndent;
  FListMarkerWidth := Data.ListMarkerWidth;
  FBlockQuoteBarWidth := Data.BlockQuoteBarWidth;
  FBlockQuoteInset := Data.BlockQuoteInset;
  FCodePadding := Data.CodePadding;
  FTableCellPadding := Data.TableCellPadding;
  FTableMinColumnWidth := Data.TableMinColumnWidth;
  FTableMaxColumnWidth := Data.TableMaxColumnWidth;
  FImagePlaceholderWidth := Data.ImagePlaceholderWidth;
  FImagePlaceholderHeight := Data.ImagePlaceholderHeight;
  FCheckboxSize := Data.CheckboxSize;
  FThematicBreakThickness := Data.ThematicBreakThickness;
  FThematicBreakSpacing := Data.ThematicBreakSpacing;
  FContentPadding := Data.ContentPadding;

  FChartBackgroundColor := Data.ChartBackgroundColor;
  FChartGridLineColor := Data.ChartGridLineColor;
  FChartTextColor := Data.ChartTextColor;
  FChartPalette := Data.ChartPalette;
  FTokenColors := Data.TokenColors;
end;

class function TMarkdownTheme.ReadHeadingFonts(const Root: TJSONObject): THeadingFontArray;
begin
  const Fonts = RequireArray(Root, HeadingFontsKey, HeadingLevelCount);

  for var Level := MinHeadingLevel to MaxHeadingLevel do
  begin
    Result[Level] := JsonToFont(Fonts.Items[Level - MinHeadingLevel], HeadingFontsKey);
  end;
end;

class function TMarkdownTheme.ReadSpacings(const Root: TJSONObject; const Name: string): THeadingSpacingArray;
begin
  const Spacings = RequireArray(Root, Name, HeadingLevelCount);

  for var Level := MinHeadingLevel to MaxHeadingLevel do
  begin
    Result[Level] := Single(RequireNumber(Spacings.Items[Level - MinHeadingLevel], Name).AsDouble);
  end;
end;

class function TMarkdownTheme.ReadHeadingColors(const Root: TJSONObject; const Defaults: THeadingColorArray): THeadingColorArray;
begin
  Result := Defaults;

  const Value = Root.GetValue(HeadingColorsKey);
  const HasHeadingColors = Assigned(Value);
  if not HasHeadingColors then
    Exit;

  const Colors = RequireArray(Root, HeadingColorsKey, HeadingLevelCount);
  for var Level := MinHeadingLevel to MaxHeadingLevel do
  begin
    const Number = RequireNumber(Colors.Items[Level - MinHeadingLevel], HeadingColorsKey);
    Result[Level] := TLayoutColor(Number.AsInt64);
  end;
end;

class function TMarkdownTheme.ReadPalette(const Root: TJSONObject): TArray<TLayoutColor>;
begin
  const Colors = RequireArray(Root, ChartPaletteKey, AnyEntryCount);
  SetLength(Result, Colors.Count);

  for var Index := 0 to Colors.Count - 1 do
  begin
    Result[Index] := TLayoutColor(RequireNumber(Colors.Items[Index], ChartPaletteKey).AsInt64);
  end;
end;

// A theme saved before the diff token kinds holds fewer colours; the kinds
// after them keep their defaults.
class function TMarkdownTheme.ReadTokenColors(const Root: TJSONObject;
  const Defaults: TTokenColorArray): TTokenColorArray;
begin
  const Colors = RequireArray(Root, CodeTokenColorsKey, AnyEntryCount);

  const HasKnownCount = ((Colors.Count = TokenColorCount) or (Colors.Count = LegacyTokenColorCount));
  if not HasKnownCount then
    raise EMarkdownError.CreateFmt(TokenColorCountMessage, [CodeTokenColorsKey, TokenColorCount,
      LegacyTokenColorCount]);

  Result := Defaults;
  for var Index := 0 to Colors.Count - 1 do
  begin
    const Kind = TSyntaxTokenKind(Index);
    const Number = RequireNumber(Colors.Items[Index], CodeTokenColorsKey);
    Result[Kind] := TLayoutColor(Number.AsInt64);
  end;
end;

class function TMarkdownTheme.ReadAlertColors(const Root: TJSONObject;
  const Defaults: TAlertColorArray): TAlertColorArray;
begin
  Result := Defaults;

  const Value = Root.GetValue(AlertColorsKey);
  const HasAlertColors = Assigned(Value);
  if not HasAlertColors then
    Exit;

  const Colors = RequireArray(Root, AlertColorsKey, AlertColorCount);
  for var Kind := Low(TMarkdownAlertKind) to High(TMarkdownAlertKind) do
  begin
    const Number = RequireNumber(Colors.Items[Ord(Kind)], AlertColorsKey);
    Result[Kind] := TLayoutColor(Number.AsInt64);
  end;
end;

class function TMarkdownTheme.JsonToFont(const Value: TJSONValue; const Name: string): TMarkdownFontStyle;
begin
  const FontObject = RequireObject(Value, Name);

  Result.FamilyName := RequireString(RequireValue(FontObject, FamilyNameKey), FamilyNameKey).Value;
  Result.Size := Single(RequireNumber(RequireValue(FontObject, FontSizeKey), FontSizeKey).AsDouble);
  Result.Bold := RequireBool(RequireValue(FontObject, BoldKey), BoldKey).AsBoolean;
  Result.Italic := RequireBool(RequireValue(FontObject, ItalicKey), ItalicKey).AsBoolean;
  Result.Underline := RequireBool(RequireValue(FontObject, UnderlineKey), UnderlineKey).AsBoolean;
  Result.Strikeout := RequireBool(RequireValue(FontObject, StrikeoutKey), StrikeoutKey).AsBoolean;
end;

class function TMarkdownTheme.ReadFontOrDefault(const Root: TJSONObject; const Name: string;
  const Default: TMarkdownFontStyle): TMarkdownFontStyle;
begin
  const Value = Root.GetValue(Name);
  if Value = nil then
  begin
    Result := Default;
    Exit;
  end;

  Result := JsonToFont(Value, Name);
end;

class function TMarkdownTheme.ReadColor(const Root: TJSONObject; const Name: string): TLayoutColor;
begin
  Result := TLayoutColor(RequireNumber(RequireValue(Root, Name), Name).AsInt64);
end;

class function TMarkdownTheme.ReadColorOrDefault(const Root: TJSONObject; const Name: string;
  const Default: TLayoutColor): TLayoutColor;
begin
  const Value = Root.GetValue(Name);
  if Value = nil then
  begin
    Result := Default;
    Exit;
  end;

  Result := TLayoutColor(RequireNumber(Value, Name).AsInt64);
end;

class function TMarkdownTheme.ReadSingle(const Root: TJSONObject; const Name: string): Single;
begin
  Result := Single(RequireNumber(RequireValue(Root, Name), Name).AsDouble);
end;

class function TMarkdownTheme.RequireArray(const Root: TJSONObject; const Name: string;
  const ExpectedCount: Integer): TJSONArray;
begin
  Result := RequireArrayValue(RequireValue(Root, Name), Name);

  const HasExpectedCount = (ExpectedCount < 0) or (Result.Count = ExpectedCount);
  if not HasExpectedCount then
    raise EMarkdownError.CreateFmt(ArrayCountMessage, [Name, ExpectedCount]);
end;

class function TMarkdownTheme.RequireValue(const Root: TJSONObject; const Name: string): TJSONValue;
begin
  Result := Root.GetValue(Name);

  if Result = nil then
    raise EMarkdownError.CreateFmt('Theme JSON is missing "%s"', [Name]);
end;

class function TMarkdownTheme.RequireNumber(const Value: TJSONValue; const Name: string): TJSONNumber;
begin
  const IsNumber = (Value is TJSONNumber);
  if not IsNumber then
    raise EMarkdownError.CreateFmt('Theme JSON value "%s" must be a number', [Name]);

  Result := TJSONNumber(Value);
end;

class function TMarkdownTheme.RequireString(const Value: TJSONValue; const Name: string): TJSONString;
begin
  const IsString = (Value is TJSONString);
  if not IsString then
    raise EMarkdownError.CreateFmt('Theme JSON value "%s" must be a string', [Name]);

  Result := TJSONString(Value);
end;

class function TMarkdownTheme.RequireBool(const Value: TJSONValue; const Name: string): TJSONBool;
begin
  const IsBool = (Value is TJSONBool);
  if not IsBool then
    raise EMarkdownError.CreateFmt('Theme JSON value "%s" must be a boolean', [Name]);

  Result := TJSONBool(Value);
end;

class function TMarkdownTheme.RequireObject(const Value: TJSONValue; const Name: string): TJSONObject;
begin
  const IsObject = (Value is TJSONObject);
  if not IsObject then
    raise EMarkdownError.CreateFmt('Theme JSON value "%s" must be an object', [Name]);

  Result := TJSONObject(Value);
end;

class function TMarkdownTheme.RequireArrayValue(const Value: TJSONValue; const Name: string): TJSONArray;
begin
  const IsArray = (Value is TJSONArray);
  if not IsArray then
    raise EMarkdownError.CreateFmt('Theme JSON value "%s" must be an array', [Name]);

  Result := TJSONArray(Value);
end;

function TMarkdownTheme.GetHeadingFont(const Level: Integer): TMarkdownFontStyle;
begin
  ValidateHeadingLevel(Level);

  Result := FHeadingFonts[Level];
end;

procedure TMarkdownTheme.SetHeadingFont(const Level: Integer; const Value: TMarkdownFontStyle);
begin
  ValidateHeadingLevel(Level);

  FHeadingFonts[Level] := Value;
end;

function TMarkdownTheme.GetHeadingSpacingAbove(const Level: Integer): Single;
begin
  ValidateHeadingLevel(Level);

  Result := FHeadingSpacingsAbove[Level];
end;

procedure TMarkdownTheme.SetHeadingSpacingAbove(const Level: Integer; const Value: Single);
begin
  ValidateHeadingLevel(Level);

  FHeadingSpacingsAbove[Level] := Value;
end;

function TMarkdownTheme.GetHeadingSpacingBelow(const Level: Integer): Single;
begin
  ValidateHeadingLevel(Level);

  Result := FHeadingSpacingsBelow[Level];
end;

procedure TMarkdownTheme.SetHeadingSpacingBelow(const Level: Integer; const Value: Single);
begin
  ValidateHeadingLevel(Level);

  FHeadingSpacingsBelow[Level] := Value;
end;

function TMarkdownTheme.GetHeadingColor(const Level: Integer): TLayoutColor;
begin
  ValidateHeadingLevel(Level);

  Result := FHeadingColors[Level];
end;

procedure TMarkdownTheme.SetHeadingColor(const Level: Integer; const Value: TLayoutColor);
begin
  ValidateHeadingLevel(Level);

  FHeadingColors[Level] := Value;
end;

procedure TMarkdownTheme.ValidateHeadingLevel(const Level: Integer);
begin
  const IsValidLevel = (Level >= MinHeadingLevel) and (Level <= MaxHeadingLevel);
  if not IsValidLevel then
    raise EMarkdownError.CreateFmt('Heading level %d is out of range %d..%d', [Level, MinHeadingLevel, MaxHeadingLevel]);
end;

function TMarkdownTheme.GetTokenColor(const Kind: TSyntaxTokenKind): TLayoutColor;
begin
  Result := FTokenColors[Kind];
end;

procedure TMarkdownTheme.SetTokenColor(const Kind: TSyntaxTokenKind; const Value: TLayoutColor);
begin
  FTokenColors[Kind] := Value;
end;

function TMarkdownTheme.GetAlertColor(const Kind: TMarkdownAlertKind): TLayoutColor;
begin
  Result := FAlertColors[Kind];
end;

procedure TMarkdownTheme.SetAlertColor(const Kind: TMarkdownAlertKind; const Value: TLayoutColor);
begin
  FAlertColors[Kind] := Value;
end;

end.
