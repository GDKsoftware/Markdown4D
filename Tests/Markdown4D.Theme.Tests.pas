unit Markdown4D.Theme.Tests;

{$SCOPEDENUMS ON}

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  Markdown4D.Theme;

type
  [TestFixture]
  TMarkdownThemeTests = class
  private
    const
      OverrideLinkColor = $FF123456;
      OverrideFamilyName = 'Override Sans';
      OverrideFontSize = 28.0;
      OverrideSpacing = 42.0;
      OverrideHeadingLevel = 2;
      OverrideSpacingLevel = 3;
      MinimumChartColors = 8;
      SingleTolerance = 0.001;
      DefaultContentPaddingValue = 16.0;
      OverrideContentPadding = 42.0;
      OverrideCodeSpanBackground = $FF7788AA;
      WrongTypeKey = 'linkColor';
      WrongTypeValue = 'not-a-color';
      OverrideDiffBackground = $FF224466;
      OverrideAlertColor = $FF6644AA;
      TokenColorsKey = 'codeTokenColors';
      LegacyTokenColorCount = 13;
      KeysAddedWithDiffAndAlerts: array[0..2] of string = ('diffInsertedBackgroundColor',
        'diffDeletedBackgroundColor', 'alertColors');
      OverrideThematicBreakSpacing = 30.0;
      GitHubBlockSpacing = 16.0;
      GitHubHeadingSpacingAbove = 24.0;
      GitHubThematicBreakSpacing = 24.0;
      PrintedFontSize = 21.0;
      // Just below and just above half brightness.
      DimGreyBackground = $FF7E7E7E;
      LightGreyBackground = $FF818181;
      HeadingColorsKey = 'headingColors';
      OverrideHeadingColor = $FF0A72A8;
      LevelWithoutColor = 3;
    class function LegacyThemeJson(const Preset: TMarkdownThemePreset): string;
    class function ThemeJsonWithArrayCount(const Key: string; const Count: Integer): string;
    class procedure TrimArray(const Root: TJSONObject; const Key: string; const Count: Integer);
    class function ParseObject(const Json: string): TJSONObject;
    class function PresetNamed(const Name: string): TMarkdownThemePreset;
    class procedure AssertInheritsAtEveryLevel(const Theme: TMarkdownTheme);

  public
    [Test]
    procedure CreateLightAndCreateDark_CoreColorsDiffer;

    [Test]
    procedure PerElementOverrides_StickAfterAssignment;

    [Test]
    procedure SaveToJson_LoadFromJson_IsByteStable;

    [Test]
    procedure ChartPalette_BothPresets_HaveAtLeastEightColors;

    [Test]
    procedure ContentPadding_BothPresets_DefaultToSixteen;

    [Test]
    procedure ContentPadding_SurvivesJsonRoundTrip;

    [Test]
    procedure MarkBackgroundColor_Presets_HaveTheirDefaults;

    [Test]
    procedure MarkBackgroundColor_SurvivesJsonRoundTrip;

    [Test]
    procedure Scaled_TwoTimes_DoublesFontsAndLengthsKeepsColours;

    [Test]
    procedure Scaled_TwoTimes_LeavesOriginalUnchanged;

    [Test]
    procedure ForPrinting_DarkPreset_GivesLightPresetWithoutPadding;

    [Test]
    procedure ForPrinting_LightThemeWithOwnFont_KeepsFontAndDropsPadding;

    [Test]
    procedure ForPrinting_BackgroundBelowHalfBrightness_GivesLightPreset;

    [Test]
    procedure ForPrinting_BackgroundAboveHalfBrightness_KeepsBackground;

    [Test]
    procedure ForPrinting_LeavesOriginalUnchanged;

    [Test]
    procedure CodeSpanBackground_BothPresets_MatchCodeBackgroundTone;

    [Test]
    procedure CodeSpanBackground_SurvivesJsonRoundTrip;

    [Test]
    procedure BlockSpacings_LightPreset_MatchGitHub;

    [Test]
    procedure ThematicBreakSpacing_SurvivesJsonRoundTrip;

    [Test]
    procedure LoadFromJson_WronglyTypedValue_RaisesMarkdownError;

    [Test]
    procedure SaveToJson_DiffAndAlertColors_SurviveRoundTrip;

    [Test]
    [TestCase('Light', 'Light')]
    [TestCase('Dark', 'Dark')]
    procedure LoadFromJson_ThemeSavedBeforeDiffAndAlerts_GetsDefaultsOfItsPreset(const PresetName: string);

    [Test]
    [TestCase('TokenColors', 'codeTokenColors,14')]
    [TestCase('AlertColors', 'alertColors,4')]
    [TestCase('HeadingColors', 'headingColors,5')]
    procedure LoadFromJson_ArrayWithWrongCount_RaisesMarkdownError(const Key: string; const Count: Integer);

    [Test]
    [TestCase('Light', 'Light')]
    [TestCase('Dark', 'Dark')]
    procedure HeadingColors_Preset_InheritAtEveryLevel(const PresetName: string);

    [Test]
    [TestCase('BelowRange', '0')]
    [TestCase('AboveRange', '7')]
    procedure HeadingColors_LevelOutOfRange_RaisesMarkdownError(const Level: Integer);

    [Test]
    procedure HeadingColors_SurviveJsonRoundTrip;

    [Test]
    procedure LoadFromJson_ThemeSavedBeforeHeadingColors_InheritsAtEveryLevel;

    [Test]
    procedure Scaled_ThemeWithHeadingColor_KeepsIt;

    [Test]
    procedure ForPrinting_LightThemeWithHeadingColor_KeepsIt;

    [Test]
    procedure ForPrinting_DarkThemeWithHeadingColor_DropsIt;
  end;

implementation

uses
  System.SysUtils,
  System.TypInfo,
  Markdown4D.Defines,
  Markdown4D.Extensions.Alerts,
  Markdown4D.Highlighter.Interfaces,
  Markdown4D.Layout.Interfaces;

// A preset as it was saved before the diff and alert colours existed:
// without their keys, and with thirteen token colours.
class function TMarkdownThemeTests.LegacyThemeJson(const Preset: TMarkdownThemePreset): string;
begin
  const Source = TMarkdownTheme.CreatePreset(Preset);
  try
    const Json = Source.SaveToJson;
    const Root = ParseObject(Json);
    try
      for var Key in KeysAddedWithDiffAndAlerts do
      begin
        const Removed = Root.RemovePair(Key);
        Removed.Free;
      end;

      TrimArray(Root, TokenColorsKey, LegacyTokenColorCount);
      Result := Root.ToJSON;
    finally
      Root.Free;
    end;
  finally
    Source.Free;
  end;
end;

// A light theme whose array under Key holds Count entries instead of its own.
class function TMarkdownThemeTests.ThemeJsonWithArrayCount(const Key: string; const Count: Integer): string;
begin
  const Source = TMarkdownTheme.CreateLight;
  try
    const Json = Source.SaveToJson;
    const Root = ParseObject(Json);
    try
      TrimArray(Root, Key, Count);
      Result := Root.ToJSON;
    finally
      Root.Free;
    end;
  finally
    Source.Free;
  end;
end;

class procedure TMarkdownThemeTests.TrimArray(const Root: TJSONObject; const Key: string; const Count: Integer);
begin
  const Value = Root.GetValue(Key);
  const Entries = Value as TJSONArray;

  for var Index := Entries.Count - 1 downto Count do
  begin
    const Removed = Entries.Remove(Index);
    Removed.Free;
  end;
end;

class function TMarkdownThemeTests.ParseObject(const Json: string): TJSONObject;
begin
  const Parsed = TJSONObject.ParseJSONValue(Json);
  Result := Parsed as TJSONObject;
end;

class function TMarkdownThemeTests.PresetNamed(const Name: string): TMarkdownThemePreset;
begin
  const Ordinal = GetEnumValue(TypeInfo(TMarkdownThemePreset), Name);
  const IsKnownName = (Ordinal >= 0);
  Assert.IsTrue(IsKnownName, Format('Unknown theme preset in test case: %s', [Name]));
  Result := TMarkdownThemePreset(Ordinal);
end;

class procedure TMarkdownThemeTests.AssertInheritsAtEveryLevel(const Theme: TMarkdownTheme);
begin
  for var Level := 1 to MaxHeadingLevel do
  begin
    Assert.AreEqual<TLayoutColor>(TMarkdownTheme.InheritedColor, Theme.HeadingColors[Level],
      Format('Heading level %d', [Level]));
  end;
end;

procedure TMarkdownThemeTests.CreateLightAndCreateDark_CoreColorsDiffer;
begin
  const Light = TMarkdownTheme.CreateLight;
  try
    const Dark = TMarkdownTheme.CreateDark;
    try
      const BackgroundsDiffer = (Light.BackgroundColor <> Dark.BackgroundColor);
      Assert.IsTrue(BackgroundsDiffer);

      const TextColorsDiffer = (Light.TextColor <> Dark.TextColor);
      Assert.IsTrue(TextColorsDiffer);

      const CodeBackgroundsDiffer = (Light.CodeBackgroundColor <> Dark.CodeBackgroundColor);
      Assert.IsTrue(CodeBackgroundsDiffer);
    finally
      Dark.Free;
    end;
  finally
    Light.Free;
  end;
end;

procedure TMarkdownThemeTests.PerElementOverrides_StickAfterAssignment;
begin
  const Theme = TMarkdownTheme.CreateLight;
  try
    Theme.LinkColor := OverrideLinkColor;
    Theme.HeadingFonts[OverrideHeadingLevel] := TMarkdownFontStyle.Create(OverrideFamilyName, OverrideFontSize, True);
    Theme.HeadingSpacingAbove[OverrideSpacingLevel] := OverrideSpacing;

    const LinkColorSticks = (Theme.LinkColor = OverrideLinkColor);
    Assert.IsTrue(LinkColorSticks);

    const HeadingFont = Theme.HeadingFonts[OverrideHeadingLevel];
    Assert.AreEqual(OverrideFamilyName, HeadingFont.FamilyName);
    Assert.AreEqual(Double(OverrideFontSize), Double(HeadingFont.Size), SingleTolerance);
    Assert.IsTrue(HeadingFont.Bold);

    Assert.AreEqual(Double(OverrideSpacing), Double(Theme.HeadingSpacingAbove[OverrideSpacingLevel]), SingleTolerance);
  finally
    Theme.Free;
  end;
end;

procedure TMarkdownThemeTests.SaveToJson_LoadFromJson_IsByteStable;
begin
  const Light = TMarkdownTheme.CreateLight;
  try
    const SavedJson = Light.SaveToJson;

    const Loaded = TMarkdownTheme.CreateDark;
    try
      Loaded.LoadFromJson(SavedJson);

      const ReloadedJson = Loaded.SaveToJson;
      Assert.AreEqual(SavedJson, ReloadedJson);
    finally
      Loaded.Free;
    end;
  finally
    Light.Free;
  end;
end;

procedure TMarkdownThemeTests.ChartPalette_BothPresets_HaveAtLeastEightColors;
begin
  const Light = TMarkdownTheme.CreateLight;
  try
    const LightHasEnoughColors = (Length(Light.ChartPalette) >= MinimumChartColors);
    Assert.IsTrue(LightHasEnoughColors);
  finally
    Light.Free;
  end;

  const Dark = TMarkdownTheme.CreateDark;
  try
    const DarkHasEnoughColors = (Length(Dark.ChartPalette) >= MinimumChartColors);
    Assert.IsTrue(DarkHasEnoughColors);
  finally
    Dark.Free;
  end;
end;

procedure TMarkdownThemeTests.MarkBackgroundColor_Presets_HaveTheirDefaults;
const
  LightMark = TLayoutColor($FFFFF8C5);
  DarkMark = TLayoutColor($26BB8009);
begin
  const Light = TMarkdownTheme.CreateLight;
  const Dark = TMarkdownTheme.CreateDark;
  try
    Assert.AreEqual<TLayoutColor>(LightMark, Light.MarkBackgroundColor);
    Assert.AreEqual<TLayoutColor>(DarkMark, Dark.MarkBackgroundColor);
  finally
    Dark.Free;
    Light.Free;
  end;
end;

procedure TMarkdownThemeTests.MarkBackgroundColor_SurvivesJsonRoundTrip;
const
  OverrideMark = TLayoutColor($FF00FF00);
begin
  const Source = TMarkdownTheme.CreateLight;
  const Loaded = TMarkdownTheme.CreateDark;
  try
    Source.MarkBackgroundColor := OverrideMark;

    Loaded.LoadFromJson(Source.SaveToJson);

    Assert.AreEqual<TLayoutColor>(OverrideMark, Loaded.MarkBackgroundColor);
  finally
    Loaded.Free;
    Source.Free;
  end;
end;

procedure TMarkdownThemeTests.Scaled_TwoTimes_DoublesFontsAndLengthsKeepsColours;
begin
  const Theme = TMarkdownTheme.CreateLight;
  try
    const Zoomed = Theme.Scaled(2);
    try
      Assert.AreEqual(Double(2 * Theme.BaseFont.Size), Double(Zoomed.BaseFont.Size), SingleTolerance);
      Assert.AreEqual(Double(2 * Theme.CodeFont.Size), Double(Zoomed.CodeFont.Size), SingleTolerance);
      Assert.AreEqual(Double(2 * Theme.HeadingFonts[1].Size), Double(Zoomed.HeadingFonts[1].Size), SingleTolerance);
      Assert.AreEqual(Double(2 * Theme.HeadingSpacingAbove[2]), Double(Zoomed.HeadingSpacingAbove[2]),
                      SingleTolerance);
      Assert.AreEqual(Double(2 * Theme.BlockSpacing), Double(Zoomed.BlockSpacing), SingleTolerance);
      Assert.AreEqual(Double(2 * Theme.ListIndent), Double(Zoomed.ListIndent), SingleTolerance);
      Assert.AreEqual(Double(2 * Theme.ContentPadding), Double(Zoomed.ContentPadding), SingleTolerance);
      Assert.AreEqual(Theme.TextColor, Zoomed.TextColor);
      Assert.AreEqual(Theme.BaseFont.FamilyName, Zoomed.BaseFont.FamilyName);
    finally
      Zoomed.Free;
    end;
  finally
    Theme.Free;
  end;
end;

procedure TMarkdownThemeTests.Scaled_TwoTimes_LeavesOriginalUnchanged;
begin
  const Theme = TMarkdownTheme.CreateLight;
  try
    const Before = Theme.SaveToJson;

    Theme.Scaled(2).Free;

    Assert.AreEqual(Before, Theme.SaveToJson);
  finally
    Theme.Free;
  end;
end;

procedure TMarkdownThemeTests.ForPrinting_DarkPreset_GivesLightPresetWithoutPadding;
begin
  const Light = TMarkdownTheme.CreateLight;
  const Dark = TMarkdownTheme.CreateDark;
  try
    const Printed = Dark.ForPrinting;
    try
      Assert.AreEqual<TLayoutColor>(Light.BackgroundColor, Printed.BackgroundColor);
      Assert.AreEqual<TLayoutColor>(Light.TextColor, Printed.TextColor);
      Assert.AreEqual<TLayoutColor>(Light.CodeBackgroundColor, Printed.CodeBackgroundColor);
      Assert.AreEqual(Double(0), Double(Printed.ContentPadding), SingleTolerance);
    finally
      Printed.Free;
    end;
  finally
    Dark.Free;
    Light.Free;
  end;
end;

procedure TMarkdownThemeTests.ForPrinting_LightThemeWithOwnFont_KeepsFontAndDropsPadding;
begin
  const Theme = TMarkdownTheme.CreateLight;
  try
    var BaseFont := Theme.BaseFont;
    BaseFont.Size := PrintedFontSize;
    Theme.BaseFont := BaseFont;
    Theme.LinkColor := OverrideLinkColor;

    const Printed = Theme.ForPrinting;
    try
      Assert.IsTrue(Printed <> Theme, 'The caller gets a copy of its own');
      Assert.AreEqual(Double(PrintedFontSize), Double(Printed.BaseFont.Size), SingleTolerance);
      Assert.AreEqual<TLayoutColor>(OverrideLinkColor, Printed.LinkColor);
      Assert.AreEqual(Double(0), Double(Printed.ContentPadding), SingleTolerance);
    finally
      Printed.Free;
    end;
  finally
    Theme.Free;
  end;
end;

// The same test of a dark background as the one that picks the defaults of a
// theme saved by an earlier version.
procedure TMarkdownThemeTests.ForPrinting_BackgroundBelowHalfBrightness_GivesLightPreset;
begin
  const Light = TMarkdownTheme.CreateLight;
  const Theme = TMarkdownTheme.CreateLight;
  try
    Theme.BackgroundColor := DimGreyBackground;

    const Printed = Theme.ForPrinting;
    try
      Assert.AreEqual<TLayoutColor>(Light.BackgroundColor, Printed.BackgroundColor);
    finally
      Printed.Free;
    end;
  finally
    Theme.Free;
    Light.Free;
  end;
end;

procedure TMarkdownThemeTests.ForPrinting_BackgroundAboveHalfBrightness_KeepsBackground;
begin
  const Theme = TMarkdownTheme.CreateLight;
  try
    Theme.BackgroundColor := LightGreyBackground;

    const Printed = Theme.ForPrinting;
    try
      Assert.AreEqual<TLayoutColor>(LightGreyBackground, Printed.BackgroundColor);
    finally
      Printed.Free;
    end;
  finally
    Theme.Free;
  end;
end;

procedure TMarkdownThemeTests.ForPrinting_LeavesOriginalUnchanged;
begin
  const Theme = TMarkdownTheme.CreateDark;
  try
    const Before = Theme.SaveToJson;

    Theme.ForPrinting.Free;

    Assert.AreEqual(Before, Theme.SaveToJson);
  finally
    Theme.Free;
  end;
end;

procedure TMarkdownThemeTests.ContentPadding_BothPresets_DefaultToSixteen;
begin
  const Light = TMarkdownTheme.CreateLight;
  try
    Assert.AreEqual(Double(DefaultContentPaddingValue), Double(Light.ContentPadding), SingleTolerance);
  finally
    Light.Free;
  end;

  const Dark = TMarkdownTheme.CreateDark;
  try
    Assert.AreEqual(Double(DefaultContentPaddingValue), Double(Dark.ContentPadding), SingleTolerance);
  finally
    Dark.Free;
  end;
end;

procedure TMarkdownThemeTests.ContentPadding_SurvivesJsonRoundTrip;
begin
  const Source = TMarkdownTheme.CreateLight;
  try
    Source.ContentPadding := OverrideContentPadding;
    const SavedJson = Source.SaveToJson;

    const Loaded = TMarkdownTheme.CreateDark;
    try
      Loaded.LoadFromJson(SavedJson);
      Assert.AreEqual(Double(OverrideContentPadding), Double(Loaded.ContentPadding), SingleTolerance);
    finally
      Loaded.Free;
    end;
  finally
    Source.Free;
  end;
end;

procedure TMarkdownThemeTests.CodeSpanBackground_BothPresets_MatchCodeBackgroundTone;
begin
  const Light = TMarkdownTheme.CreateLight;
  try
    const LightMatchesTone = (Light.CodeSpanBackgroundColor = Light.CodeBackgroundColor);
    Assert.IsTrue(LightMatchesTone);
  finally
    Light.Free;
  end;

  const Dark = TMarkdownTheme.CreateDark;
  try
    const DarkMatchesTone = (Dark.CodeSpanBackgroundColor = Dark.CodeBackgroundColor);
    Assert.IsTrue(DarkMatchesTone);
  finally
    Dark.Free;
  end;
end;

procedure TMarkdownThemeTests.CodeSpanBackground_SurvivesJsonRoundTrip;
begin
  const Source = TMarkdownTheme.CreateLight;
  try
    Source.CodeSpanBackgroundColor := OverrideCodeSpanBackground;
    const SavedJson = Source.SaveToJson;

    const Loaded = TMarkdownTheme.CreateDark;
    try
      Loaded.LoadFromJson(SavedJson);

      const RoundTrips = (Loaded.CodeSpanBackgroundColor = OverrideCodeSpanBackground);
      Assert.IsTrue(RoundTrips);
    finally
      Loaded.Free;
    end;
  finally
    Source.Free;
  end;
end;

procedure TMarkdownThemeTests.BlockSpacings_LightPreset_MatchGitHub;
begin
  const Theme = TMarkdownTheme.CreateLight;
  try
    Assert.AreEqual(Double(GitHubBlockSpacing), Double(Theme.BlockSpacing), SingleTolerance);
    Assert.AreEqual(Double(GitHubThematicBreakSpacing), Double(Theme.ThematicBreakSpacing), SingleTolerance);

    for var Level := 1 to MaxHeadingLevel do
    begin
      Assert.AreEqual(Double(GitHubHeadingSpacingAbove), Double(Theme.HeadingSpacingAbove[Level]), SingleTolerance);
      Assert.AreEqual(Double(GitHubBlockSpacing), Double(Theme.HeadingSpacingBelow[Level]), SingleTolerance);
    end;
  finally
    Theme.Free;
  end;
end;

procedure TMarkdownThemeTests.ThematicBreakSpacing_SurvivesJsonRoundTrip;
begin
  const Source = TMarkdownTheme.CreateLight;
  try
    Source.ThematicBreakSpacing := OverrideThematicBreakSpacing;
    const SavedJson = Source.SaveToJson;

    const Loaded = TMarkdownTheme.CreateDark;
    try
      Loaded.LoadFromJson(SavedJson);
      Assert.AreEqual(Double(OverrideThematicBreakSpacing), Double(Loaded.ThematicBreakSpacing), SingleTolerance);
    finally
      Loaded.Free;
    end;
  finally
    Source.Free;
  end;
end;

procedure TMarkdownThemeTests.LoadFromJson_WronglyTypedValue_RaisesMarkdownError;
begin
  const Source = TMarkdownTheme.CreateLight;
  try
    const ValidJson = Source.SaveToJson;

    const Root = TJSONObject.ParseJSONValue(ValidJson) as TJSONObject;
    try
      Root.RemovePair(WrongTypeKey).Free;
      Root.AddPair(WrongTypeKey, TJSONString.Create(WrongTypeValue));
      const InvalidJson = Root.ToJSON;

      const Target = TMarkdownTheme.CreateLight;
      try
        Assert.WillRaise(
          procedure
          begin
            Target.LoadFromJson(InvalidJson);
          end, EMarkdownError);
      finally
        Target.Free;
      end;
    finally
      Root.Free;
    end;
  finally
    Source.Free;
  end;
end;

procedure TMarkdownThemeTests.SaveToJson_DiffAndAlertColors_SurviveRoundTrip;
begin
  const Source = TMarkdownTheme.CreateLight;
  try
    Source.DiffInsertedBackgroundColor := OverrideDiffBackground;
    Source.AlertColors[TMarkdownAlertKind.Tip] := OverrideAlertColor;
    const SavedJson = Source.SaveToJson;

    const Loaded = TMarkdownTheme.CreateDark;
    try
      Loaded.LoadFromJson(SavedJson);

      Assert.AreEqual<TLayoutColor>(OverrideDiffBackground, Loaded.DiffInsertedBackgroundColor);
      Assert.AreEqual<TLayoutColor>(OverrideAlertColor, Loaded.AlertColors[TMarkdownAlertKind.Tip]);
      Assert.AreEqual<TLayoutColor>(Source.AlertColors[TMarkdownAlertKind.Caution],
        Loaded.AlertColors[TMarkdownAlertKind.Caution]);
    finally
      Loaded.Free;
    end;
  finally
    Source.Free;
  end;
end;

procedure TMarkdownThemeTests.LoadFromJson_ThemeSavedBeforeDiffAndAlerts_GetsDefaultsOfItsPreset(
  const PresetName: string);
begin
  const Preset = PresetNamed(PresetName);
  const Json = LegacyThemeJson(Preset);

  var OtherPreset := TMarkdownThemePreset.Light;
  const IsLight = (Preset = TMarkdownThemePreset.Light);
  if IsLight then
    OtherPreset := TMarkdownThemePreset.Dark;

  const Expected = TMarkdownTheme.CreatePreset(Preset);
  try
    const Loaded = TMarkdownTheme.CreatePreset(OtherPreset);
    try
      Loaded.LoadFromJson(Json);

      Assert.AreEqual<TLayoutColor>(Expected.TokenColors[TSyntaxTokenKind.CDataSection],
        Loaded.TokenColors[TSyntaxTokenKind.CDataSection]);
      Assert.AreEqual<TLayoutColor>(Expected.TokenColors[TSyntaxTokenKind.Inserted],
        Loaded.TokenColors[TSyntaxTokenKind.Inserted]);
      Assert.AreEqual<TLayoutColor>(Expected.DiffDeletedBackgroundColor, Loaded.DiffDeletedBackgroundColor);
      Assert.AreEqual<TLayoutColor>(Expected.AlertColors[TMarkdownAlertKind.Warning],
        Loaded.AlertColors[TMarkdownAlertKind.Warning]);
    finally
      Loaded.Free;
    end;
  finally
    Expected.Free;
  end;
end;

procedure TMarkdownThemeTests.LoadFromJson_ArrayWithWrongCount_RaisesMarkdownError(const Key: string;
  const Count: Integer);
begin
  const Json = ThemeJsonWithArrayCount(Key, Count);

  const Target = TMarkdownTheme.CreateLight;
  try
    Assert.WillRaise(
      procedure
      begin
        Target.LoadFromJson(Json);
      end, EMarkdownError);
  finally
    Target.Free;
  end;
end;

procedure TMarkdownThemeTests.HeadingColors_Preset_InheritAtEveryLevel(const PresetName: string);
begin
  const Preset = PresetNamed(PresetName);
  const Theme = TMarkdownTheme.CreatePreset(Preset);
  try
    AssertInheritsAtEveryLevel(Theme);
  finally
    Theme.Free;
  end;
end;

procedure TMarkdownThemeTests.HeadingColors_LevelOutOfRange_RaisesMarkdownError(const Level: Integer);
begin
  const Theme = TMarkdownTheme.CreateLight;
  try
    Assert.WillRaise(
      procedure
      begin
        Theme.HeadingColors[Level] := OverrideHeadingColor;
      end, EMarkdownError);
  finally
    Theme.Free;
  end;
end;

procedure TMarkdownThemeTests.HeadingColors_SurviveJsonRoundTrip;
begin
  const Source = TMarkdownTheme.CreateLight;
  const Loaded = TMarkdownTheme.CreateLight;
  try
    Source.HeadingColors[OverrideHeadingLevel] := OverrideHeadingColor;
    Loaded.HeadingColors[LevelWithoutColor] := OverrideHeadingColor;

    const SavedJson = Source.SaveToJson;
    Loaded.LoadFromJson(SavedJson);

    Assert.AreEqual<TLayoutColor>(OverrideHeadingColor, Loaded.HeadingColors[OverrideHeadingLevel]);
    Assert.AreEqual<TLayoutColor>(TMarkdownTheme.InheritedColor, Loaded.HeadingColors[LevelWithoutColor]);
  finally
    Loaded.Free;
    Source.Free;
  end;
end;

procedure TMarkdownThemeTests.LoadFromJson_ThemeSavedBeforeHeadingColors_InheritsAtEveryLevel;
begin
  const Theme = TMarkdownTheme.CreateLight;
  try
    const SavedJson = Theme.SaveToJson;
    const Root = ParseObject(SavedJson);
    try
      const Removed = Root.RemovePair(HeadingColorsKey);
      Removed.Free;
      const EarlierJson = Root.ToJSON;

      Theme.HeadingColors[OverrideHeadingLevel] := OverrideHeadingColor;
      Theme.LoadFromJson(EarlierJson);
    finally
      Root.Free;
    end;

    AssertInheritsAtEveryLevel(Theme);
  finally
    Theme.Free;
  end;
end;

procedure TMarkdownThemeTests.Scaled_ThemeWithHeadingColor_KeepsIt;
begin
  const Theme = TMarkdownTheme.CreateLight;
  try
    Theme.HeadingColors[OverrideHeadingLevel] := OverrideHeadingColor;

    const Zoomed = Theme.Scaled(2);
    try
      Assert.AreEqual<TLayoutColor>(OverrideHeadingColor, Zoomed.HeadingColors[OverrideHeadingLevel]);
    finally
      Zoomed.Free;
    end;
  finally
    Theme.Free;
  end;
end;

procedure TMarkdownThemeTests.ForPrinting_LightThemeWithHeadingColor_KeepsIt;
begin
  const Theme = TMarkdownTheme.CreateLight;
  try
    Theme.HeadingColors[OverrideHeadingLevel] := OverrideHeadingColor;

    const Printed = Theme.ForPrinting;
    try
      Assert.AreEqual<TLayoutColor>(OverrideHeadingColor, Printed.HeadingColors[OverrideHeadingLevel]);
    finally
      Printed.Free;
    end;
  finally
    Theme.Free;
  end;
end;

procedure TMarkdownThemeTests.ForPrinting_DarkThemeWithHeadingColor_DropsIt;
begin
  const Theme = TMarkdownTheme.CreateDark;
  try
    Theme.HeadingColors[OverrideHeadingLevel] := OverrideHeadingColor;

    const Printed = Theme.ForPrinting;
    try
      AssertInheritsAtEveryLevel(Printed);
    finally
      Printed.Free;
    end;
  finally
    Theme.Free;
  end;
end;

end.
