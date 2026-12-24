unit Markdown4D.Fmx.Viewer.ImageLimits.Tests;

{$SCOPEDENUMS ON}

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Markdown4D.Fmx.Viewer;

type
  [TestFixture]
  TFmxViewerImageLimitsTests = class
  private
    const
      ControlWidth = 400.0;
      ControlHeight = 300.0;
      SmallWidth = 40;
      SmallHeight = 30;
      EdgePastThePixelLimit = 9000;
      ImageFileName = 'picture.png';
      MissingFileName = 'missing.png';
      ThreeSpellingsFormat = '![a](%0:s/picture.png) ![b](%0:s/./picture.png) ![c](%0:s/././picture.png)';
      SpellingCount = 3;
      ArrivalTimeoutMilliseconds = 10000;
      PumpMilliseconds = 10;
      ImageMarkdownFormat = '![x](%s)';
      PngWidthOffset = 16;
      PngHeightOffset = 20;
      NoByteBound = 0;
    var
      FViewer: TMarkdownViewer;
      FFolder: string;
      FImagesLoadedCount: Integer;
    function ThreeImagesMarkdown: string;
    function ImageWidths(const Viewer: TMarkdownViewer): TArray<Single>;
    procedure CountImagesLoaded(Sender: TObject);
    procedure WaitForImagesLoaded;
    procedure WaitUntilNothingIsPending;
    function ImagePath: string;
    function ImageWidthOf(const FileName: string; const MaxBytes: Integer): Single;
    function WritePng: Int64;
    procedure AnnounceSize(const Width, Height: Cardinal);
    class procedure StoreBigEndian(const Value: Cardinal; const Data: TBytes; const Offset: Integer); static;

  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;

    [Test]
    procedure LocalImage_WithinTheLimits_Loads;
    [Test]
    procedure LocalImage_LargerThanMaxBytes_IsShownAsMissing;
    [Test]
    procedure LocalImage_AnnouncingMorePixelsThanTheLimit_IsShownAsMissing;

    [Test]
    procedure LocalImages_ReadWhileTheTextIsSet_AreLaidOutOnce;
    [Test]
    procedure LocalImages_ReadWhileTheTextIsSet_LeaveNothingPending;
    [Test]
    procedure LocalImages_ReadInBackground_ArriveLaterAndAreAnnouncedOnce;
    [Test]
    procedure ImagesLoaded_TextSetWhileTheAnnouncementWaits_IsNotRaisedForTheNewText;
  end;

implementation

uses
  System.IOUtils,
  System.Classes,
  System.Diagnostics,
  FMX.Graphics,
  Markdown4D.Layout.Interfaces,
  Markdown4D.Layout.DisplayList;

{ TFmxViewerImageLimitsTests }

procedure TFmxViewerImageLimitsTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(FFolder);
  FImagesLoadedCount := 0;

  FViewer := TMarkdownViewer.Create(nil);
  FViewer.Width := ControlWidth;
  FViewer.Height := ControlHeight;
end;

procedure TFmxViewerImageLimitsTests.TearDown;
begin
  FViewer.Free;
  FViewer := nil;

  // Only the one file this fixture writes, and then the folder it made.
  if TFile.Exists(ImagePath) then
    TFile.Delete(ImagePath);
  TDirectory.Delete(FFolder);
end;

function TFmxViewerImageLimitsTests.ImagePath: string;
begin
  Result := TPath.Combine(FFolder, ImageFileName);
end;

function TFmxViewerImageLimitsTests.ImageWidthOf(const FileName: string; const MaxBytes: Integer): Single;
begin
  const Destination = TPath.Combine(FFolder, FileName).Replace('\', '/');

  FViewer.Images.MaxBytes := MaxBytes;
  FViewer.Text := Format(ImageMarkdownFormat, [Destination]);

  const DisplayList = FViewer.DisplayList;
  for var Index := 0 to DisplayList.ItemCount - 1 do
  begin
    var Image: IDisplayImage;
    if Supports(DisplayList.Items[Index], IDisplayImage, Image) then
    begin
      Result := Image.Bounds.Width;
      Exit;
    end;
  end;

  raise EAssertionFailed.Create('The document shows no image item');
end;

function TFmxViewerImageLimitsTests.WritePng: Int64;
begin
  const Bitmap = TBitmap.Create(SmallWidth, SmallHeight);
  try
    Bitmap.SaveToFile(ImagePath);
  finally
    Bitmap.Free;
  end;

  Result := TFile.GetSize(ImagePath);
end;

// Rewrites the size in the header of the file and leaves its pixels as they
// are, so the file announces more than it holds.
procedure TFmxViewerImageLimitsTests.AnnounceSize(const Width, Height: Cardinal);
begin
  const Data = TFile.ReadAllBytes(ImagePath);

  StoreBigEndian(Width, Data, PngWidthOffset);
  StoreBigEndian(Height, Data, PngHeightOffset);

  TFile.WriteAllBytes(ImagePath, Data);
end;

class procedure TFmxViewerImageLimitsTests.StoreBigEndian(const Value: Cardinal; const Data: TBytes; const Offset: Integer);
begin
  Data[Offset] := Byte(Value shr 24);
  Data[Offset + 1] := Byte(Value shr 16);
  Data[Offset + 2] := Byte(Value shr 8);
  Data[Offset + 3] := Byte(Value);
end;

procedure TFmxViewerImageLimitsTests.LocalImage_WithinTheLimits_Loads;
begin
  const FileSize = WritePng;

  const Width = ImageWidthOf(ImageFileName, FileSize);

  Assert.AreEqual<Single>(SmallWidth, Width);
end;

procedure TFmxViewerImageLimitsTests.LocalImage_LargerThanMaxBytes_IsShownAsMissing;
begin
  const FileSize = WritePng;
  const MissingWidth = ImageWidthOf(MissingFileName, FileSize);

  const Width = ImageWidthOf(ImageFileName, FileSize - 1);

  Assert.AreEqual(MissingWidth, Width);
end;

procedure TFmxViewerImageLimitsTests.LocalImage_AnnouncingMorePixelsThanTheLimit_IsShownAsMissing;
begin
  WritePng;
  AnnounceSize(EdgePastThePixelLimit, EdgePastThePixelLimit);
  const MissingWidth = ImageWidthOf(MissingFileName, NoByteBound);

  const Width = ImageWidthOf(ImageFileName, NoByteBound);

  Assert.AreEqual(MissingWidth, Width);
end;

function TFmxViewerImageLimitsTests.ThreeImagesMarkdown: string;
begin
  const Folder = FFolder.Replace('\', '/');

  Result := Format(ThreeSpellingsFormat, [Folder]);
end;

function TFmxViewerImageLimitsTests.ImageWidths(const Viewer: TMarkdownViewer): TArray<Single>;
begin
  Result := [];

  const DisplayList = Viewer.DisplayList;
  for var Index := 0 to DisplayList.ItemCount - 1 do
  begin
    var Image: IDisplayImage;
    if Supports(DisplayList.Items[Index], IDisplayImage, Image) then
      Result := Result + [Image.Bounds.Width];
  end;
end;

procedure TFmxViewerImageLimitsTests.CountImagesLoaded(Sender: TObject);
begin
  Inc(FImagesLoadedCount);
end;

// What a background read hands over reaches the main thread through its
// queue, which a test has to empty itself.
procedure TFmxViewerImageLimitsTests.WaitForImagesLoaded;
begin
  const Watch = TStopwatch.StartNew;

  while (FImagesLoadedCount = 0) and (Watch.ElapsedMilliseconds < ArrivalTimeoutMilliseconds) do
  begin
    CheckSynchronize(PumpMilliseconds);
  end;

  CheckSynchronize(PumpMilliseconds);
end;

// Stops right after the turn that handed over the last image. With one image
// that is before the turn that announces it.
procedure TFmxViewerImageLimitsTests.WaitUntilNothingIsPending;
begin
  const Watch = TStopwatch.StartNew;

  while (FViewer.PendingImageCount > 0) and (Watch.ElapsedMilliseconds < ArrivalTimeoutMilliseconds) do
  begin
    CheckSynchronize(PumpMilliseconds);
  end;
end;

procedure TFmxViewerImageLimitsTests.LocalImages_ReadWhileTheTextIsSet_AreLaidOutOnce;
begin
  WritePng;
  const LayoutsBefore = FViewer.LayoutCount;

  FViewer.Text := ThreeImagesMarkdown;

  const ForTheTextAndForTheImages = 2;
  Assert.AreEqual(LayoutsBefore + ForTheTextAndForTheImages, FViewer.LayoutCount);
end;

procedure TFmxViewerImageLimitsTests.LocalImages_ReadWhileTheTextIsSet_LeaveNothingPending;
begin
  WritePng;
  FViewer.OnImagesLoaded := CountImagesLoaded;

  FViewer.Text := ThreeImagesMarkdown;

  const Widths = ImageWidths(FViewer);
  Assert.AreEqual(0, FViewer.PendingImageCount);
  Assert.AreEqual(SpellingCount, Integer(Length(Widths)));
  Assert.AreEqual<Single>(SmallWidth, Widths[0]);
  Assert.AreEqual(0, FImagesLoadedCount);
end;

procedure TFmxViewerImageLimitsTests.LocalImages_ReadInBackground_ArriveLaterAndAreAnnouncedOnce;
begin
  WritePng;
  FViewer.Images.LoadFilesInBackground := True;
  FViewer.OnImagesLoaded := CountImagesLoaded;

  FViewer.Text := ThreeImagesMarkdown;
  const PendingAfterTheText = FViewer.PendingImageCount;
  WaitForImagesLoaded;

  const Widths = ImageWidths(FViewer);
  Assert.AreEqual(SpellingCount, PendingAfterTheText);
  Assert.AreEqual(0, FViewer.PendingImageCount);
  Assert.AreEqual(1, FImagesLoadedCount);
  Assert.AreEqual(SpellingCount, Integer(Length(Widths)));
  for var Width in Widths do
  begin
    Assert.AreEqual<Single>(SmallWidth, Width);
  end;
end;

procedure TFmxViewerImageLimitsTests.ImagesLoaded_TextSetWhileTheAnnouncementWaits_IsNotRaisedForTheNewText;
begin
  WritePng;
  FViewer.Images.LoadFilesInBackground := True;
  FViewer.OnImagesLoaded := CountImagesLoaded;
  FViewer.Text := Format(ImageMarkdownFormat, [TPath.Combine(FFolder, ImageFileName).Replace('\', '/')]);
  WaitUntilNothingIsPending;
  const AnnouncedBeforeTheNewText = FImagesLoadedCount;

  FViewer.Text := 'A text without images.';
  const PendingAfterTheNewText = FViewer.PendingImageCount;
  CheckSynchronize(PumpMilliseconds);
  CheckSynchronize(PumpMilliseconds);

  Assert.AreEqual(0, AnnouncedBeforeTheNewText, 'The announcement of the first text is still waiting when the second is set');
  Assert.AreEqual(0, PendingAfterTheNewText);
  Assert.AreEqual(0, FImagesLoadedCount, 'A text that had nothing to wait for is not announced');
end;

end.
