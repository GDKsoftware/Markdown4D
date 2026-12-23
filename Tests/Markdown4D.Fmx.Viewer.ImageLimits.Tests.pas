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
      ImageMarkdownFormat = '![x](%s)';
      PngWidthOffset = 16;
      PngHeightOffset = 20;
      NoByteBound = 0;
    var
      FViewer: TMarkdownViewer;
      FFolder: string;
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
  end;

implementation

uses
  System.IOUtils,
  FMX.Graphics,
  Markdown4D.Layout.Interfaces,
  Markdown4D.Layout.DisplayList;

{ TFmxViewerImageLimitsTests }

procedure TFmxViewerImageLimitsTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(FFolder);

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

end.
