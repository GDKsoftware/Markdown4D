unit Markdown4D.Vcl.FrontMatter.Tests;

{$SCOPEDENUMS ON}

interface

uses
  System.UITypes,
  DUnitX.TestFramework,
  Markdown4D.Vcl.Viewer,
  Markdown4D.Vcl.Editor,
  Markdown4D.Tests.HostForm;

type
  [TestFixture]
  TVclFrontMatterTests = class
  private
    const
      HostWidth = 400;
      HostHeight = 300;
      FrontMatterMarkdown = '---'#10'title: Hello'#10'tags: [alpha, beta]'#10'---'#10'Body';
      PaintWidth = 200;
      PaintHeight = 80;
    var
      FHostForm: TTestHostForm;
    function NewHostedViewer: TMarkdownViewer;
    class function PaintedPixels(const Editor: TMarkdownEditor): TArray<TColor>; static;

  public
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
  Vcl.Graphics,
  Markdown4D.Defines,
  Markdown4D.Layout.DisplayList,
  Markdown4D.Tests.DisplayList.Helpers;

procedure TVclFrontMatterTests.TearDown;
begin
  FHostForm.Free;
  FHostForm := nil;
end;

function TVclFrontMatterTests.NewHostedViewer: TMarkdownViewer;
begin
  FHostForm := TTestHostForm.Create(nil);
  FHostForm.ClientWidth := HostWidth;
  FHostForm.ClientHeight := HostHeight;

  Result := TMarkdownViewer.Create(FHostForm);
  Result.Visible := False;
  Result.Parent := FHostForm;
  Result.SetBounds(0, 0, HostWidth, HostHeight);
  Result.HandleNeeded;
end;

procedure TVclFrontMatterTests.FrontMatter_WithTheExtension_ShowsPropertiesAtTheTop;
begin
  const Viewer = NewHostedViewer;
  Viewer.SyntaxExtensions := [TMarkdownSyntaxExtension.FrontMatter];

  Viewer.Text := FrontMatterMarkdown;

  const DisplayList = Viewer.DisplayList;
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

procedure TVclFrontMatterTests.FrontMatter_WithTheExtension_ShowsEveryListItemApart;
begin
  const Viewer = NewHostedViewer;
  Viewer.SyntaxExtensions := [TMarkdownSyntaxExtension.FrontMatter];

  Viewer.Text := FrontMatterMarkdown;

  const DisplayList = Viewer.DisplayList;
  const Alpha = TMarkdownTestDisplayListHelpers.TextRunShowing(DisplayList, 'alpha');
  const Beta = TMarkdownTestDisplayListHelpers.TextRunShowing(DisplayList, 'beta');
  Assert.IsNotNull(Alpha);
  Assert.IsNotNull(Beta);
  Assert.IsTrue(Alpha.Bounds.Right < Beta.Bounds.Left, 'The items should stand side by side');
end;

procedure TVclFrontMatterTests.FrontMatter_WithTheExtensionOff_ShowsTheKeysAsAHeading;
begin
  const Viewer = NewHostedViewer;

  Viewer.Text := FrontMatterMarkdown;

  const DisplayList = Viewer.DisplayList;
  Assert.IsFalse(TMarkdownTestDisplayListHelpers.ShowsText(DisplayList, 'title'));
  Assert.IsTrue(DisplayList.Items[0].Kind = TDisplayItemKind.Line, 'The dashes should show as a thematic break');
end;

procedure TVclFrontMatterTests.SelectedMarkdown_AllSelected_GivesTheSourceBack;
begin
  const Viewer = NewHostedViewer;
  Viewer.SyntaxExtensions := [TMarkdownSyntaxExtension.FrontMatter];
  Viewer.Text := FrontMatterMarkdown;

  Viewer.SelectAll;

  const Expected = FrontMatterMarkdown.Replace(LineFeed, sLineBreak);
  Assert.AreEqual(Expected, Viewer.SelectedMarkdown);
end;

procedure TVclFrontMatterTests.Editor_FrontMatter_PaintsTheBlockAsCode;
begin
  const Editor = TMarkdownEditor.Create(nil);
  try
    Editor.Text := FrontMatterMarkdown;
    const MarkdownPixels = PaintedPixels(Editor);

    Editor.SyntaxExtensions := [TMarkdownSyntaxExtension.FrontMatter];
    const FrontMatterPixels = PaintedPixels(Editor);

    var DifferentPixels := 0;
    for var Index := 0 to High(MarkdownPixels) do
    begin
      if MarkdownPixels[Index] <> FrontMatterPixels[Index] then
        Inc(DifferentPixels);
    end;

    Assert.IsTrue(DifferentPixels > 0, 'With FrontMatter the block takes the colours of a code block');
  finally
    Editor.Free;
  end;
end;

class function TVclFrontMatterTests.PaintedPixels(const Editor: TMarkdownEditor): TArray<TColor>;
begin
  const Bitmap = TBitmap.Create;
  try
    Bitmap.SetSize(PaintWidth, PaintHeight);
    Editor.PaintTo(Bitmap);

    SetLength(Result, PaintWidth * PaintHeight);
    for var YIndex := 0 to PaintHeight - 1 do
    begin
      for var XIndex := 0 to PaintWidth - 1 do
      begin
        Result[YIndex * PaintWidth + XIndex] := Bitmap.Canvas.Pixels[XIndex, YIndex];
      end;
    end;
  finally
    Bitmap.Free;
  end;
end;

end.
