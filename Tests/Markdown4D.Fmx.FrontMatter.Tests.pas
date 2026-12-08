unit Markdown4D.Fmx.FrontMatter.Tests;

{$SCOPEDENUMS ON}

interface

uses
  DUnitX.TestFramework,
  Markdown4D.Fmx.Viewer;

type
  [TestFixture]
  TFmxFrontMatterTests = class
  private
    const
      ControlWidth = 400.0;
      ControlHeight = 300.0;
      FrontMatterMarkdown = '---'#10'title: Hello'#10'tags: [alpha, beta]'#10'---'#10'Body';
      PaintWidth = 200;
      PaintHeight = 80;
    var
      FViewer: TMarkdownViewer;

  public
    [Setup]
    procedure Setup;

    [TearDown]
    procedure TearDown;

    [Test]
    procedure FrontMatter_WithTheExtension_ShowsPropertiesAtTheTop;

    [Test]
    procedure FrontMatter_WithTheExtension_ShowsEveryListItemApart;

    [Test]
    procedure FrontMatter_WithTheExtensionOff_ShowsTheKeysAsAHeading;

    [Test]
    procedure SelectedMarkdown_AllSelected_GivesTheSourceBack;

    [Test]
    procedure Editor_FrontMatter_PaintsTheBlockAsCode;
  end;

implementation

uses
  System.SysUtils,
  FMX.Graphics,
  Markdown4D.Fmx.Editor,
  Markdown4D.Defines,
  Markdown4D.Layout.DisplayList,
  Markdown4D.Tests.DisplayList.Helpers;

procedure TFmxFrontMatterTests.Setup;
begin
  FViewer := TMarkdownViewer.Create(nil);
  FViewer.Width := ControlWidth;
  FViewer.Height := ControlHeight;
end;

procedure TFmxFrontMatterTests.TearDown;
begin
  FViewer.Free;
  FViewer := nil;
end;

procedure TFmxFrontMatterTests.FrontMatter_WithTheExtension_ShowsPropertiesAtTheTop;
begin
  FViewer.SyntaxExtensions := [TMarkdownSyntaxExtension.FrontMatter];

  FViewer.Text := FrontMatterMarkdown;

  const DisplayList = FViewer.DisplayList;
  const Key = TMarkdownTestDisplayListHelpers.TextRunShowing(DisplayList, 'title');
  const Value = TMarkdownTestDisplayListHelpers.TextRunShowing(DisplayList, 'Hello');
  const Body = TMarkdownTestDisplayListHelpers.TextRunShowing(DisplayList, 'Body');
  Assert.IsNotNull(Key, 'The key should show on its own');
  Assert.IsNotNull(Value, 'The value should show on its own');
  Assert.IsTrue(Key.Bounds.Right < Value.Bounds.Left, 'The value should stand right of the key');
  Assert.AreEqual(Double(Key.Bounds.Top), Double(Value.Bounds.Top), 0.01);
  Assert.IsTrue(Body.Bounds.Top > Value.Bounds.Bottom, 'The body should follow the properties');
  Assert.AreEqual('title', TMarkdownTestDisplayListHelpers.TextRuns(DisplayList)[0]);
end;

procedure TFmxFrontMatterTests.FrontMatter_WithTheExtension_ShowsEveryListItemApart;
begin
  FViewer.SyntaxExtensions := [TMarkdownSyntaxExtension.FrontMatter];

  FViewer.Text := FrontMatterMarkdown;

  const DisplayList = FViewer.DisplayList;
  const Alpha = TMarkdownTestDisplayListHelpers.TextRunShowing(DisplayList, 'alpha');
  const Beta = TMarkdownTestDisplayListHelpers.TextRunShowing(DisplayList, 'beta');
  Assert.IsNotNull(Alpha);
  Assert.IsNotNull(Beta);
  Assert.IsTrue(Alpha.Bounds.Right < Beta.Bounds.Left, 'The items should stand side by side');
end;

procedure TFmxFrontMatterTests.FrontMatter_WithTheExtensionOff_ShowsTheKeysAsAHeading;
begin
  FViewer.Text := FrontMatterMarkdown;

  const DisplayList = FViewer.DisplayList;
  Assert.IsFalse(TMarkdownTestDisplayListHelpers.ShowsText(DisplayList, 'title'));
  Assert.IsTrue(DisplayList.Items[0].Kind = TDisplayItemKind.Line, 'The dashes should show as a thematic break');
end;

procedure TFmxFrontMatterTests.SelectedMarkdown_AllSelected_GivesTheSourceBack;
begin
  FViewer.SyntaxExtensions := [TMarkdownSyntaxExtension.FrontMatter];
  FViewer.Text := FrontMatterMarkdown;

  FViewer.SelectAll;

  const Expected = FrontMatterMarkdown.Replace(LineFeed, sLineBreak);
  Assert.AreEqual(Expected, FViewer.SelectedMarkdown);
end;

procedure TFmxFrontMatterTests.Editor_FrontMatter_PaintsTheBlockAsCode;
begin
  const Editor = TMarkdownEditor.Create(nil);
  const MarkdownPaint = TBitmap.Create(PaintWidth, PaintHeight);
  const FrontMatterPaint = TBitmap.Create(PaintWidth, PaintHeight);
  try
    Editor.Text := FrontMatterMarkdown;
    Editor.PaintTo(MarkdownPaint);

    Editor.SyntaxExtensions := [TMarkdownSyntaxExtension.FrontMatter];
    Editor.PaintTo(FrontMatterPaint);

    const IsSamePaint = MarkdownPaint.EqualsBitmap(FrontMatterPaint);
    Assert.IsFalse(IsSamePaint, 'With FrontMatter the block takes the colours of a code block');
  finally
    FrontMatterPaint.Free;
    MarkdownPaint.Free;
    Editor.Free;
  end;
end;

end.
