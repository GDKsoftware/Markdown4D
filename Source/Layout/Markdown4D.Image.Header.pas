unit Markdown4D.Image.Header;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

// Reads the pixel size an encoded image announces, without decoding it. A few
// kilobytes of PNG, JPEG, GIF or BMP can ask a decoder for gigabytes of pixels,
// so the size is held against the pixel limit before a decoder sees the bytes.

interface

uses
  System.SysUtils;

type
  TMarkdownImageHeader = class
  strict private
    const
      PngSignature: array[0..7] of Byte = ($89, $50, $4E, $47, $0D, $0A, $1A, $0A);
      PngHeaderChunk: array[0..3] of Byte = ($49, $48, $44, $52);
      PngHeaderChunkOffset = 12;
      PngWidthOffset = 16;
      PngHeightOffset = 20;
      PngHeaderLength = 24;
      GifSignature: array[0..2] of Byte = ($47, $49, $46);
      GifWidthOffset = 6;
      GifHeightOffset = 8;
      GifHeaderLength = 10;
      BmpSignature: array[0..1] of Byte = ($42, $4D);
      BmpInfoSizeOffset = 14;
      BmpSizeFieldsOffset = 18;
      BmpCoreInfoSize = 12;
      BmpCoreHeaderLength = 22;
      BmpHeaderLength = 26;
      JpegSignature: array[0..1] of Byte = ($FF, $D8);
      JpegMarkerPrefix = $FF;
      JpegFirstFrameMarker = $C0;
      JpegLastFrameMarker = $CF;
      JpegHuffmanTableMarker = $C4;
      JpegExtensionMarker = $C8;
      JpegArithmeticTableMarker = $CC;
      JpegFirstStandaloneMarker = $D0;
      JpegLastStandaloneMarker = $D9;
      JpegTemporaryMarker = $01;
      JpegFrameHeightOffset = 3;
      JpegFrameWidthOffset = 5;
      JpegFrameSizeLength = 7;
    class function StartsWith(const Data: TBytes; const Signature: array of Byte; const Offset: Integer): Boolean; static;
    class function BigEndianWord(const Data: TBytes; const Offset: Integer): Integer; static;
    class function LittleEndianWord(const Data: TBytes; const Offset: Integer): Integer; static;
    class function BigEndianCardinal(const Data: TBytes; const Offset: Integer): Int64; static;
    class function LittleEndianInteger(const Data: TBytes; const Offset: Integer): Int64; static;
    class function TryReadPngSize(const Data: TBytes; out Width, Height: Int64): Boolean; static;
    class function TryReadGifSize(const Data: TBytes; out Width, Height: Int64): Boolean; static;
    class function TryReadBmpSize(const Data: TBytes; out Width, Height: Int64): Boolean; static;
    class function TryReadJpegSize(const Data: TBytes; out Width, Height: Int64): Boolean; static;
    class function IsJpegFrameMarker(const Marker: Byte): Boolean; static;
    class function IsJpegStandaloneMarker(const Marker: Byte): Boolean; static;

  public
    // False for a format this unit does not read, and for a header cut short.
    class function TryReadSize(const Data: TBytes; out Width, Height: Int64): Boolean; static;
    // Whether the image may go to a decoder: its announced size stays within
    // TMarkdownPixelRaster.MaxPixels, or it is in a format whose size this unit
    // cannot read.
    class function FitsThePixelLimit(const Data: TBytes): Boolean; static;
  end;

implementation

uses
  Markdown4D.Image.Rasterizer;

{ TMarkdownImageHeader }

class function TMarkdownImageHeader.FitsThePixelLimit(const Data: TBytes): Boolean;
begin
  var Width: Int64;
  var Height: Int64;
  if not TryReadSize(Data, Width, Height) then
  begin
    Result := True;
    Exit;
  end;

  const HasRoomForEveryRow = (Height <= 0) or (Width <= TMarkdownPixelRaster.MaxPixels div Height);

  Result := (Width >= 0) and HasRoomForEveryRow;
end;

class function TMarkdownImageHeader.TryReadSize(const Data: TBytes; out Width, Height: Int64): Boolean;
begin
  Result := TryReadPngSize(Data, Width, Height) or
            TryReadGifSize(Data, Width, Height) or
            TryReadBmpSize(Data, Width, Height) or
            TryReadJpegSize(Data, Width, Height);
end;

class function TMarkdownImageHeader.TryReadPngSize(const Data: TBytes; out Width, Height: Int64): Boolean;
begin
  Width := 0;
  Height := 0;

  const IsPng = (Length(Data) >= PngHeaderLength) and
                StartsWith(Data, PngSignature, 0) and
                StartsWith(Data, PngHeaderChunk, PngHeaderChunkOffset);
  if not IsPng then
  begin
    Result := False;
    Exit;
  end;

  Width := BigEndianCardinal(Data, PngWidthOffset);
  Height := BigEndianCardinal(Data, PngHeightOffset);
  Result := True;
end;

class function TMarkdownImageHeader.TryReadGifSize(const Data: TBytes; out Width, Height: Int64): Boolean;
begin
  Width := 0;
  Height := 0;

  const IsGif = (Length(Data) >= GifHeaderLength) and StartsWith(Data, GifSignature, 0);
  if not IsGif then
  begin
    Result := False;
    Exit;
  end;

  Width := LittleEndianWord(Data, GifWidthOffset);
  Height := LittleEndianWord(Data, GifHeightOffset);
  Result := True;
end;

class function TMarkdownImageHeader.TryReadBmpSize(const Data: TBytes; out Width, Height: Int64): Boolean;
begin
  Width := 0;
  Height := 0;

  const IsBmp = (Length(Data) >= BmpCoreHeaderLength) and StartsWith(Data, BmpSignature, 0);
  if not IsBmp then
  begin
    Result := False;
    Exit;
  end;

  const InfoSize = LittleEndianInteger(Data, BmpInfoSizeOffset);
  const HasCoreHeader = (InfoSize = BmpCoreInfoSize);
  if HasCoreHeader then
  begin
    Width := LittleEndianWord(Data, BmpSizeFieldsOffset);
    Height := LittleEndianWord(Data, BmpSizeFieldsOffset + SizeOf(Word));
    Result := True;
    Exit;
  end;

  const HasBothFields = (Length(Data) >= BmpHeaderLength);
  if not HasBothFields then
  begin
    Result := False;
    Exit;
  end;

  // A bitmap stored top down carries its height as a negative number.
  Width := LittleEndianInteger(Data, BmpSizeFieldsOffset);
  Height := Abs(LittleEndianInteger(Data, BmpSizeFieldsOffset + SizeOf(Integer)));
  Result := True;
end;

// Walks the segments up to the first frame header, which is where a JPEG
// states its size. Fill bytes and the markers without a length are stepped
// over one byte at a time.
class function TMarkdownImageHeader.TryReadJpegSize(const Data: TBytes; out Width, Height: Int64): Boolean;
begin
  Width := 0;
  Height := 0;
  Result := False;

  const IsJpeg = (Length(Data) > Length(JpegSignature)) and StartsWith(Data, JpegSignature, 0);
  if not IsJpeg then
    Exit;

  var Offset := Length(JpegSignature);
  while Offset + 1 < Length(Data) do
  begin
    const Marker = Data[Offset + 1];
    const IsSegmentStart = (Data[Offset] = JpegMarkerPrefix) and (Marker <> JpegMarkerPrefix);
    if (not IsSegmentStart) or IsJpegStandaloneMarker(Marker) then
    begin
      Inc(Offset);
      Continue;
    end;

    const SegmentStart = Offset + 2;
    if IsJpegFrameMarker(Marker) then
    begin
      const HasSize = (SegmentStart + JpegFrameSizeLength <= Length(Data));
      if not HasSize then
        Exit;

      Height := BigEndianWord(Data, SegmentStart + JpegFrameHeightOffset);
      Width := BigEndianWord(Data, SegmentStart + JpegFrameWidthOffset);
      Result := True;
      Exit;
    end;

    const HasLength = (SegmentStart + 1 < Length(Data));
    if not HasLength then
      Exit;

    Offset := SegmentStart + BigEndianWord(Data, SegmentStart);
  end;
end;

class function TMarkdownImageHeader.IsJpegFrameMarker(const Marker: Byte): Boolean;
begin
  const IsInFrameRange = (Marker >= JpegFirstFrameMarker) and (Marker <= JpegLastFrameMarker);
  const IsTableOrExtension = (Marker = JpegHuffmanTableMarker) or
                             (Marker = JpegExtensionMarker) or
                             (Marker = JpegArithmeticTableMarker);

  Result := IsInFrameRange and not IsTableOrExtension;
end;

class function TMarkdownImageHeader.IsJpegStandaloneMarker(const Marker: Byte): Boolean;
begin
  const IsRestartOrBoundary = (Marker >= JpegFirstStandaloneMarker) and (Marker <= JpegLastStandaloneMarker);

  Result := IsRestartOrBoundary or (Marker = JpegTemporaryMarker) or (Marker = 0);
end;

class function TMarkdownImageHeader.StartsWith(const Data: TBytes; const Signature: array of Byte;
  const Offset: Integer): Boolean;
begin
  const HasRoom = (Offset + Length(Signature) <= Length(Data));
  if not HasRoom then
  begin
    Result := False;
    Exit;
  end;

  for var Index := 0 to High(Signature) do
  begin
    if Data[Offset + Index] <> Signature[Index] then
    begin
      Result := False;
      Exit;
    end;
  end;

  Result := True;
end;

class function TMarkdownImageHeader.BigEndianWord(const Data: TBytes; const Offset: Integer): Integer;
begin
  Result := (Integer(Data[Offset]) shl 8) or Data[Offset + 1];
end;

class function TMarkdownImageHeader.LittleEndianWord(const Data: TBytes; const Offset: Integer): Integer;
begin
  Result := (Integer(Data[Offset + 1]) shl 8) or Data[Offset];
end;

class function TMarkdownImageHeader.BigEndianCardinal(const Data: TBytes; const Offset: Integer): Int64;
begin
  Result := (Int64(BigEndianWord(Data, Offset)) shl 16) or BigEndianWord(Data, Offset + SizeOf(Word));
end;

class function TMarkdownImageHeader.LittleEndianInteger(const Data: TBytes; const Offset: Integer): Int64;
begin
  const Unsigned = (Int64(LittleEndianWord(Data, Offset + SizeOf(Word))) shl 16) or LittleEndianWord(Data, Offset);

  Result := Integer(Unsigned and $FFFFFFFF);
end;

end.
