unit Markdown4D.Viewer.ImageLimits.Tests;

{$SCOPEDENUMS ON}

interface

uses
  System.SysUtils,
  System.Classes,
  DUnitX.TestFramework,
  Markdown4D.Vcl.Viewer,
  Markdown4D.Tests.HostForm;

type
  [TestFixture]
  TViewerImageLimitsTests = class
  private
    const
      HostWidth = 400;
      HostHeight = 300;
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
      PngSignature: array[0..7] of Byte = ($89, $50, $4E, $47, $0D, $0A, $1A, $0A);
      PngHeaderChunkName = 'IHDR';
      PngDataChunkName = 'IDAT';
      PngEndChunkName = 'IEND';
      PngOneBitGrayscale: array[0..4] of Byte = (1, 0, 0, 0, 0);
      BitsPerByte = 8;
    var
      FHostForm: TTestHostForm;
      FFolder: string;
      FImagesLoadedCount: Integer;
    function ThreeImagesMarkdown: string;
    function ImageWidths(const Viewer: TMarkdownViewer): TArray<Single>;
    procedure CountImagesLoaded(Sender: TObject);
    procedure WaitForImagesLoaded;
    procedure WaitUntilNothingIsPending(const Viewer: TMarkdownViewer);
    function NewHostedViewer: TMarkdownViewer;
    function ImageWidthOf(const FileName: string; const MaxBytes: Integer): Single;
    function WritePng(const Width, Height: Integer): Int64;
    class function PngOf(const Width, Height: Integer): TBytes; static;
    class function PngHeaderOf(const Width, Height: Cardinal): TBytes; static;
    class function CompressedEmptyRows(const Width, Height: Integer): TBytes; static;
    class procedure AppendChunk(const Stream: TStream; const Name: string; const Data: TBytes); static;
    class procedure WriteBigEndian(const Stream: TStream; const Value: Cardinal); static;
    class function BigEndianOf(const Value: Cardinal): TBytes; static;
    class function GifHeaderOf(const Width, Height: Word): TBytes; static;
    class function BmpHeaderOf(const Width, Height: Integer): TBytes; static;
    class function JpegHeaderOf(const Width, Height: Word): TBytes; static;

  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;

    [Test]
    [TestCase('Small', '40,30')]
    [TestCase('Wider than high', '70000,3')]
    [TestCase('Past the 32-bit pixel count', '100000,100000')]
    procedure ReadSize_Png_GivesTheAnnouncedSize(const Width, Height: Integer);
    [Test]
    procedure ReadSize_Gif_GivesTheAnnouncedSize;
    [Test]
    [TestCase('Bottom up', '640,480,480')]
    [TestCase('Top down', '640,-480,480')]
    procedure ReadSize_Bmp_GivesTheAnnouncedSize(const Width, StoredHeight, ExpectedHeight: Integer);
    [Test]
    procedure ReadSize_Jpeg_GivesTheSizeOfTheFirstFrame;
    [Test]
    procedure ReadSize_UnknownOrCutShortData_IsNotRead;

    [Test]
    [TestCase('At the pixel limit', '8192,8192,True')]
    [TestCase('One row past the pixel limit', '8192,8193,False')]
    [TestCase('One column past the pixel limit', '8193,8192,False')]
    [TestCase('Past the 32-bit pixel count', '100000,100000,False')]
    [TestCase('Small', '40,30,True')]
    procedure FitsThePixelLimit_Png_IsDecidedOnTheAnnouncedSize(const Width, Height: Integer; const ExpectedFits: Boolean);
    [Test]
    procedure FitsThePixelLimit_DataInAnotherFormat_IsLeftToTheDecoder;

    [Test]
    [TestCase('One byte under the file size', '-1,False')]
    [TestCase('Exactly the file size', '0,True')]
    [TestCase('One byte over the file size', '1,True')]
    procedure ReadImageFile_ByteBound_DecidesOnTheFileSize(const BoundMinusSize: Integer; const ExpectedRead: Boolean);
    [Test]
    procedure ReadImageFile_NoByteBound_ReadsTheFile;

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

    [Test]
    [TestCase('A file that exists', 'picture.png,True')]
    [TestCase('A file that does not exist', 'missing.png,False')]
    procedure FileRead_OnItsOwnThread_HandsOverWhatItRead(const FileName: string; const ExpectedRead: Boolean);
  end;

implementation

uses
  System.IOUtils,
  System.ZLib,
  System.Diagnostics,
  System.SyncObjs,
  Markdown4D.Layout.Interfaces,
  Markdown4D.Layout.DisplayList,
  Markdown4D.Image.Header,
  Markdown4D.Viewer.ImageFileRead,
  Markdown4D.Viewer.Shared;

{ TViewerImageLimitsTests }

procedure TViewerImageLimitsTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(FFolder);
  FImagesLoadedCount := 0;
end;

procedure TViewerImageLimitsTests.TearDown;
begin
  FHostForm.Free;
  FHostForm := nil;

  // Only the one file this fixture writes, and then the folder it made.
  const ImagePath = TPath.Combine(FFolder, ImageFileName);
  if TFile.Exists(ImagePath) then
    TFile.Delete(ImagePath);
  TDirectory.Delete(FFolder);
end;

function TViewerImageLimitsTests.NewHostedViewer: TMarkdownViewer;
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

function TViewerImageLimitsTests.ImageWidthOf(const FileName: string; const MaxBytes: Integer): Single;
begin
  const Viewer = NewHostedViewer;
  try
    Viewer.Images.MaxBytes := MaxBytes;
    Viewer.Text := Format(ImageMarkdownFormat, [TPath.Combine(FFolder, FileName).Replace('\', '/')]);

    const DisplayList = Viewer.DisplayList;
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
  finally
    Viewer.Free;
    FHostForm.Free;
    FHostForm := nil;
  end;
end;

function TViewerImageLimitsTests.WritePng(const Width, Height: Integer): Int64;
begin
  const Data = PngOf(Width, Height);
  TFile.WriteAllBytes(TPath.Combine(FFolder, ImageFileName), Data);

  Result := Length(Data);
end;

// A complete one bit grayscale PNG in which every pixel is black. Its size on
// disk stays small however many pixels it announces.
class function TViewerImageLimitsTests.PngOf(const Width, Height: Integer): TBytes;
begin
  const Stream = TBytesStream.Create;
  try
    Stream.WriteBuffer(PngSignature, Length(PngSignature));
    AppendChunk(Stream, PngHeaderChunkName, Copy(PngHeaderOf(Width, Height), Length(PngSignature) + 8, 13));
    AppendChunk(Stream, PngDataChunkName, CompressedEmptyRows(Width, Height));
    AppendChunk(Stream, PngEndChunkName, nil);

    Result := Copy(Stream.Bytes, 0, Stream.Size);
  finally
    Stream.Free;
  end;
end;

// Signature, chunk length, chunk name and the thirteen bytes of the header
// chunk: all a reader needs to learn the size.
class function TViewerImageLimitsTests.PngHeaderOf(const Width, Height: Cardinal): TBytes;
begin
  const Stream = TBytesStream.Create;
  try
    Stream.WriteBuffer(PngSignature, Length(PngSignature));
    WriteBigEndian(Stream, Length(PngOneBitGrayscale) + 2 * SizeOf(Cardinal));
    Stream.WriteBuffer(TEncoding.ASCII.GetBytes(PngHeaderChunkName), Length(PngHeaderChunkName));
    WriteBigEndian(Stream, Width);
    WriteBigEndian(Stream, Height);
    Stream.WriteBuffer(PngOneBitGrayscale, Length(PngOneBitGrayscale));

    Result := Copy(Stream.Bytes, 0, Stream.Size);
  finally
    Stream.Free;
  end;
end;

class function TViewerImageLimitsTests.CompressedEmptyRows(const Width, Height: Integer): TBytes;
begin
  const FilterByteLength = 1;
  var Row: TBytes;
  SetLength(Row, FilterByteLength + (Width + BitsPerByte - 1) div BitsPerByte);

  const Target = TBytesStream.Create;
  try
    const Compressor = TZCompressionStream.Create(Target);
    try
      for var RowIndex := 1 to Height do
      begin
        Compressor.WriteBuffer(Row, Length(Row));
      end;
    finally
      Compressor.Free;
    end;

    Result := Copy(Target.Bytes, 0, Target.Size);
  finally
    Target.Free;
  end;
end;

class procedure TViewerImageLimitsTests.AppendChunk(const Stream: TStream; const Name: string; const Data: TBytes);
begin
  const NameAndData = TEncoding.ASCII.GetBytes(Name) + Data;
  const Checksum = crc32(0, @NameAndData[0], Length(NameAndData));

  WriteBigEndian(Stream, Length(Data));
  Stream.WriteBuffer(NameAndData, Length(NameAndData));
  WriteBigEndian(Stream, Checksum);
end;

class procedure TViewerImageLimitsTests.WriteBigEndian(const Stream: TStream; const Value: Cardinal);
begin
  const Encoded = BigEndianOf(Value);
  Stream.WriteBuffer(Encoded, Length(Encoded));
end;

class function TViewerImageLimitsTests.BigEndianOf(const Value: Cardinal): TBytes;
begin
  Result := [Byte(Value shr 24), Byte(Value shr 16), Byte(Value shr 8), Byte(Value)];
end;

class function TViewerImageLimitsTests.GifHeaderOf(const Width, Height: Word): TBytes;
begin
  Result := TEncoding.ASCII.GetBytes('GIF89a') + [Byte(Width), Byte(Width shr 8), Byte(Height), Byte(Height shr 8)];
end;

class function TViewerImageLimitsTests.BmpHeaderOf(const Width, Height: Integer): TBytes;
begin
  const InfoHeaderSize = 40;
  const WidthBits = Cardinal(Width);
  const HeightBits = Cardinal(Height);
  var FileHeader: TBytes;
  SetLength(FileHeader, 14);
  FileHeader[0] := Ord('B');
  FileHeader[1] := Ord('M');

  Result := FileHeader + [InfoHeaderSize, 0, 0, 0] +
            [Byte(WidthBits), Byte(WidthBits shr 8), Byte(WidthBits shr 16), Byte(WidthBits shr 24)] +
            [Byte(HeightBits), Byte(HeightBits shr 8), Byte(HeightBits shr 16), Byte(HeightBits shr 24)];
end;

// Start of image, an application segment to step over, then a baseline frame.
class function TViewerImageLimitsTests.JpegHeaderOf(const Width, Height: Word): TBytes;
begin
  Result := [$FF, $D8, $FF, $E0, $00, $04, $00, $00, $FF, $C0, $00, $11, $08,
             Byte(Height shr 8), Byte(Height), Byte(Width shr 8), Byte(Width)];
end;

procedure TViewerImageLimitsTests.ReadSize_Png_GivesTheAnnouncedSize(const Width, Height: Integer);
begin
  var ReadWidth: Int64;
  var ReadHeight: Int64;
  const WasRead = TMarkdownImageHeader.TryReadSize(PngHeaderOf(Width, Height), ReadWidth, ReadHeight);

  Assert.IsTrue(WasRead);
  Assert.AreEqual(Int64(Width), ReadWidth);
  Assert.AreEqual(Int64(Height), ReadHeight);
end;

procedure TViewerImageLimitsTests.ReadSize_Gif_GivesTheAnnouncedSize;
begin
  var Width: Int64;
  var Height: Int64;
  const WasRead = TMarkdownImageHeader.TryReadSize(GifHeaderOf(1024, 768), Width, Height);

  Assert.IsTrue(WasRead);
  Assert.AreEqual(Int64(1024), Width);
  Assert.AreEqual(Int64(768), Height);
end;

procedure TViewerImageLimitsTests.ReadSize_Bmp_GivesTheAnnouncedSize(const Width, StoredHeight, ExpectedHeight: Integer);
begin
  var ReadWidth: Int64;
  var ReadHeight: Int64;
  const WasRead = TMarkdownImageHeader.TryReadSize(BmpHeaderOf(Width, StoredHeight), ReadWidth, ReadHeight);

  Assert.IsTrue(WasRead);
  Assert.AreEqual(Int64(Width), ReadWidth);
  Assert.AreEqual(Int64(ExpectedHeight), ReadHeight);
end;

procedure TViewerImageLimitsTests.ReadSize_Jpeg_GivesTheSizeOfTheFirstFrame;
begin
  var Width: Int64;
  var Height: Int64;
  const WasRead = TMarkdownImageHeader.TryReadSize(JpegHeaderOf(1600, 1200), Width, Height);

  Assert.IsTrue(WasRead);
  Assert.AreEqual(Int64(1600), Width);
  Assert.AreEqual(Int64(1200), Height);
end;

procedure TViewerImageLimitsTests.ReadSize_UnknownOrCutShortData_IsNotRead;
begin
  var Width: Int64;
  var Height: Int64;
  const CutShortPng = Copy(PngHeaderOf(SmallWidth, SmallHeight), 0, 20);
  const CutShortJpeg = Copy(JpegHeaderOf(SmallWidth, SmallHeight), 0, 12);

  Assert.IsFalse(TMarkdownImageHeader.TryReadSize(nil, Width, Height), 'Empty');
  Assert.IsFalse(TMarkdownImageHeader.TryReadSize(TEncoding.ASCII.GetBytes('<svg/>'), Width, Height), 'Other format');
  Assert.IsFalse(TMarkdownImageHeader.TryReadSize(CutShortPng, Width, Height), 'PNG cut short');
  Assert.IsFalse(TMarkdownImageHeader.TryReadSize(CutShortJpeg, Width, Height), 'JPEG cut short');
end;

procedure TViewerImageLimitsTests.FitsThePixelLimit_Png_IsDecidedOnTheAnnouncedSize(const Width, Height: Integer; const ExpectedFits: Boolean);
begin
  const Fits = TMarkdownImageHeader.FitsThePixelLimit(PngHeaderOf(Width, Height));

  Assert.AreEqual(ExpectedFits, Fits);
end;

procedure TViewerImageLimitsTests.FitsThePixelLimit_DataInAnotherFormat_IsLeftToTheDecoder;
begin
  Assert.IsTrue(TMarkdownImageHeader.FitsThePixelLimit(TEncoding.ASCII.GetBytes('II*'#0)));
end;

procedure TViewerImageLimitsTests.ReadImageFile_ByteBound_DecidesOnTheFileSize(const BoundMinusSize: Integer; const ExpectedRead: Boolean);
begin
  const FileSize = WritePng(SmallWidth, SmallHeight);
  const FilePath = TPath.Combine(FFolder, ImageFileName);

  var Data: TBytes;
  const WasRead = TMarkdownViewerShared.TryReadImageFile(FilePath, FileSize + BoundMinusSize, Data);

  Assert.AreEqual(ExpectedRead, WasRead);
  if ExpectedRead then
    Assert.AreEqual(FileSize, Int64(Length(Data)))
  else
    Assert.AreEqual(Int64(0), Int64(Length(Data)));
end;

procedure TViewerImageLimitsTests.ReadImageFile_NoByteBound_ReadsTheFile;
begin
  const NoBound = 0;
  const FileSize = WritePng(SmallWidth, SmallHeight);

  var Data: TBytes;
  const WasRead = TMarkdownViewerShared.TryReadImageFile(TPath.Combine(FFolder, ImageFileName), NoBound, Data);

  Assert.IsTrue(WasRead);
  Assert.AreEqual(FileSize, Int64(Length(Data)));
end;

procedure TViewerImageLimitsTests.LocalImage_WithinTheLimits_Loads;
begin
  const FileSize = WritePng(SmallWidth, SmallHeight);

  const Width = ImageWidthOf(ImageFileName, FileSize);

  Assert.AreEqual<Single>(SmallWidth, Width);
end;

procedure TViewerImageLimitsTests.LocalImage_LargerThanMaxBytes_IsShownAsMissing;
begin
  const FileSize = WritePng(SmallWidth, SmallHeight);
  const MissingWidth = ImageWidthOf(MissingFileName, FileSize);

  const Width = ImageWidthOf(ImageFileName, FileSize - 1);

  Assert.AreEqual(MissingWidth, Width);
end;

procedure TViewerImageLimitsTests.LocalImage_AnnouncingMorePixelsThanTheLimit_IsShownAsMissing;
begin
  const NoBound = 0;
  WritePng(EdgePastThePixelLimit, EdgePastThePixelLimit);
  const MissingWidth = ImageWidthOf(MissingFileName, NoBound);

  const Width = ImageWidthOf(ImageFileName, NoBound);

  Assert.AreEqual(MissingWidth, Width);
end;

procedure TViewerImageLimitsTests.FileRead_OnItsOwnThread_HandsOverWhatItRead(const FileName: string; const ExpectedRead: Boolean);
begin
  const NothingYet = -1;
  const NoByteBound = 0;
  const FileSize = WritePng(SmallWidth, SmallHeight);
  var ReadLength := NothingYet;
  var WasFileRead := False;

  const FileRead = TMarkdownImageFileRead.Start(TPath.Combine(FFolder, FileName), NoByteBound,
    procedure(const WasRead: Boolean; const Data: TBytes)
    begin
      WasFileRead := WasRead;
      TInterlocked.Exchange(ReadLength, Length(Data));
    end);

  const Watch = TStopwatch.StartNew;
  while (TInterlocked.CompareExchange(ReadLength, NothingYet, NothingYet) = NothingYet) and (Watch.ElapsedMilliseconds < ArrivalTimeoutMilliseconds) do
  begin
    Sleep(PumpMilliseconds);
  end;
  const HadSomethingToBreakOff = FileRead.Cancel;

  Assert.IsTrue(FileRead.IsFinished);
  Assert.IsFalse(HadSomethingToBreakOff, 'A read that has ended leaves nothing to break off');
  Assert.AreEqual(ExpectedRead, WasFileRead);
  if ExpectedRead then
    Assert.AreEqual(Integer(FileSize), ReadLength)
  else
    Assert.AreEqual(0, ReadLength);
end;

function TViewerImageLimitsTests.ThreeImagesMarkdown: string;
begin
  const Folder = FFolder.Replace('\', '/');

  Result := Format(ThreeSpellingsFormat, [Folder]);
end;

function TViewerImageLimitsTests.ImageWidths(const Viewer: TMarkdownViewer): TArray<Single>;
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

procedure TViewerImageLimitsTests.CountImagesLoaded(Sender: TObject);
begin
  Inc(FImagesLoadedCount);
end;

// What a background read hands over reaches the main thread through its
// queue, which a test has to empty itself.
procedure TViewerImageLimitsTests.WaitForImagesLoaded;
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
procedure TViewerImageLimitsTests.WaitUntilNothingIsPending(const Viewer: TMarkdownViewer);
begin
  const Watch = TStopwatch.StartNew;

  while (Viewer.PendingImageCount > 0) and (Watch.ElapsedMilliseconds < ArrivalTimeoutMilliseconds) do
  begin
    CheckSynchronize(PumpMilliseconds);
  end;
end;

procedure TViewerImageLimitsTests.LocalImages_ReadWhileTheTextIsSet_AreLaidOutOnce;
begin
  WritePng(SmallWidth, SmallHeight);
  const Viewer = NewHostedViewer;
  const LayoutsBefore = Viewer.LayoutCount;

  Viewer.Text := ThreeImagesMarkdown;

  const ForTheTextAndForTheImages = 2;
  Assert.AreEqual(LayoutsBefore + ForTheTextAndForTheImages, Viewer.LayoutCount);
end;

procedure TViewerImageLimitsTests.LocalImages_ReadWhileTheTextIsSet_LeaveNothingPending;
begin
  WritePng(SmallWidth, SmallHeight);
  const Viewer = NewHostedViewer;
  Viewer.OnImagesLoaded := CountImagesLoaded;

  Viewer.Text := ThreeImagesMarkdown;

  const Widths = ImageWidths(Viewer);
  Assert.AreEqual(0, Viewer.PendingImageCount);
  Assert.AreEqual(SpellingCount, Integer(Length(Widths)));
  Assert.AreEqual<Single>(SmallWidth, Widths[0]);
  Assert.AreEqual(0, FImagesLoadedCount);
end;

procedure TViewerImageLimitsTests.LocalImages_ReadInBackground_ArriveLaterAndAreAnnouncedOnce;
begin
  WritePng(SmallWidth, SmallHeight);
  const Viewer = NewHostedViewer;
  Viewer.Images.LoadFilesInBackground := True;
  Viewer.OnImagesLoaded := CountImagesLoaded;

  Viewer.Text := ThreeImagesMarkdown;
  const PendingAfterTheText = Viewer.PendingImageCount;
  WaitForImagesLoaded;

  const Widths = ImageWidths(Viewer);
  Assert.AreEqual(SpellingCount, PendingAfterTheText);
  Assert.AreEqual(0, Viewer.PendingImageCount);
  Assert.AreEqual(1, FImagesLoadedCount);
  Assert.AreEqual(SpellingCount, Integer(Length(Widths)));
  for var Width in Widths do
  begin
    Assert.AreEqual<Single>(SmallWidth, Width);
  end;
end;

procedure TViewerImageLimitsTests.ImagesLoaded_TextSetWhileTheAnnouncementWaits_IsNotRaisedForTheNewText;
begin
  WritePng(SmallWidth, SmallHeight);
  const Viewer = NewHostedViewer;
  Viewer.Images.LoadFilesInBackground := True;
  Viewer.OnImagesLoaded := CountImagesLoaded;
  Viewer.Text := Format(ImageMarkdownFormat, [TPath.Combine(FFolder, ImageFileName).Replace('\', '/')]);
  WaitUntilNothingIsPending(Viewer);
  const AnnouncedBeforeTheNewText = FImagesLoadedCount;

  Viewer.Text := 'A text without images.';
  const PendingAfterTheNewText = Viewer.PendingImageCount;
  CheckSynchronize(PumpMilliseconds);
  CheckSynchronize(PumpMilliseconds);

  Assert.AreEqual(0, AnnouncedBeforeTheNewText, 'The announcement of the first text is still waiting when the second is set');
  Assert.AreEqual(0, PendingAfterTheNewText);
  Assert.AreEqual(0, FImagesLoadedCount, 'A text that had nothing to wait for is not announced');
end;

end.
