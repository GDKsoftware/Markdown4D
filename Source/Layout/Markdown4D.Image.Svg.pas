unit Markdown4D.Image.Svg;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

// Markdown4D.Image.Svg.Xml would otherwise put a second namespace Xml next to the one of the RTL in C++.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D_IMAGE_SVG'}

{$SCOPEDENUMS ON}

interface

uses
  System.SysUtils,
  System.Math;

type
  // A rasterized SVG as a tightly packed, top-down, premultiplied BGRA pixel
  // buffer (stride = Width * 4). This format drops straight into both a VCL
  // 32-bit TBitmap and an FMX TBitmapData without per-pixel conversion.
  TMarkdownSvgRaster = record
    Width: Integer;
    Height: Integer;
    Pixels: TBytes;
  end;

  // Renders SVG bytes into a raster. MaxWidth/MaxHeight are upper bounds in
  // pixels; pass 0 to render at the document's intrinsic size. Returns False
  // when the bytes cannot be rendered.
  TMarkdownSvgRasterizer = reference to function(const Svg: TBytes;
    const MaxWidth, MaxHeight: Single; out Raster: TMarkdownSvgRaster): Boolean;

  // Optional SVG support for the viewers. The core stays dependency-free: a
  // rasterizer engine registers itself here, and the viewers route SVG image
  // bytes through it when one is present.
  TMarkdownSvgSupport = class
  strict private
    class var FRasterizer: TMarkdownSvgRasterizer;
  public
    class procedure RegisterRasterizer(const Rasterizer: TMarkdownSvgRasterizer); static;
    class function IsAvailable: Boolean; static;
    class function LooksLikeSvg(const Data: TBytes): Boolean; static;
    class function TryRasterize(const Svg: TBytes; const MaxWidth, MaxHeight: Single;
      out Raster: TMarkdownSvgRaster): Boolean; static;
  end;

implementation

const
  SvgSniffByteCount = 1024;
  SvgRootTag = '<svg';
  BytesPerPixel = 4;

class procedure TMarkdownSvgSupport.RegisterRasterizer(const Rasterizer: TMarkdownSvgRasterizer);
begin
  FRasterizer := Rasterizer;
end;

class function TMarkdownSvgSupport.IsAvailable: Boolean;
begin
  Result := Assigned(FRasterizer);
end;

class function TMarkdownSvgSupport.LooksLikeSvg(const Data: TBytes): Boolean;
begin
  const Available = Length(Data);
  if Available = 0 then
  begin
    Result := False;
    Exit;
  end;

  const SniffLength = Min(Available, SvgSniffByteCount);
  var Ascii := '';
  SetLength(Ascii, SniffLength);
  for var Index := 0 to SniffLength - 1 do
    Ascii[Index + 1] := Char(Data[Index]);

  Result := Ascii.ToLowerInvariant.Contains(SvgRootTag);
end;

class function TMarkdownSvgSupport.TryRasterize(const Svg: TBytes; const MaxWidth, MaxHeight: Single;
  out Raster: TMarkdownSvgRaster): Boolean;
begin
  Raster := Default(TMarkdownSvgRaster);
  if not Assigned(FRasterizer) then
  begin
    Result := False;
    Exit;
  end;

  try
    Result := FRasterizer(Svg, MaxWidth, MaxHeight, Raster);
  except
    // Deliberately broad: the bytes come from the document, the rasterizer is a
    // third-party engine that signals every failure with a plain Exception, and
    // an unrenderable image must never take the viewer down with it.
    on Exception do
      Result := False;
  end;

  // In 64 bits, so a size whose byte count does not fit an Integer cannot pass
  // for a buffer that is large enough.
  const RequiredBytes = Int64(Raster.Width) * Int64(Raster.Height) * BytesPerPixel;
  const HasPixels = (Raster.Width > 0) and (Raster.Height > 0) and (Length(Raster.Pixels) >= RequiredBytes);
  Result := Result and HasPixels;
end;

end.
