unit Markdown4D.Layout.BlockOverride;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

interface

uses
  Markdown4D.Ast.Interfaces,
  Markdown4D.Extensions.Interfaces,
  Markdown4D.Layout.Interfaces,
  Markdown4D.Layout.DisplayList,
  Markdown4D.Theme;

type
  IExtensionCanvas = interface
    ['{4B9F1D62-8C07-4A53-9E21-3D6B0F5A7C84}']
    function MeasureText(const Text: string; const Font: TMarkdownFontStyle): TLayoutSizeF;
    procedure DrawText(const TopLeft: TLayoutPointF; const Text: string; const Font: TMarkdownFontStyle;
      const Color: TLayoutColor);
    procedure DrawLine(const StartPoint, EndPoint: TLayoutPointF; const Color: TLayoutColor; const StrokeWidth: Single);
    procedure DrawDashedLine(const StartPoint, EndPoint: TLayoutPointF; const Color: TLayoutColor;
      const StrokeWidth: Single);
    procedure FillRectangle(const Bounds: TLayoutRectF; const Color: TLayoutColor);
    procedure DrawRectangle(const Bounds: TLayoutRectF; const StrokeColor: TLayoutColor; const StrokeWidth: Single);
    procedure FillAndStrokeRectangle(const Bounds: TLayoutRectF; const FillColor, StrokeColor: TLayoutColor;
      const StrokeWidth: Single);
    procedure FillPolygon(const Points: TArray<TLayoutPointF>; const Color: TLayoutColor);
    procedure DrawPolygon(const Points: TArray<TLayoutPointF>; const StrokeColor: TLayoutColor;
      const StrokeWidth: Single);
    procedure FillAndStrokePolygon(const Points: TArray<TLayoutPointF>; const FillColor, StrokeColor: TLayoutColor;
      const StrokeWidth: Single);
    procedure FillWedge(const Center: TLayoutPointF; const OuterRadius, InnerRadius, StartAngle, SweepAngle: Single;
      const Color: TLayoutColor);
    procedure DrawWedge(const Center: TLayoutPointF; const OuterRadius, InnerRadius, StartAngle, SweepAngle: Single;
      const StrokeColor: TLayoutColor; const StrokeWidth: Single);
    procedure FillAndStrokeWedge(const Center: TLayoutPointF; const OuterRadius, InnerRadius, StartAngle,
      SweepAngle: Single; const FillColor, StrokeColor: TLayoutColor; const StrokeWidth: Single);
    procedure DrawImage(const Bounds: TLayoutRectF; const Source, AltText: string);
    procedure SaveState;
    procedure SetClip(const Bounds: TLayoutRectF);
    procedure RestoreState;
  end;

  // A canvas that can attribute what is drawn to a link. What is drawn
  // between BeginLink and EndLink is clickable as that link in the viewer; a
  // canvas without this interface draws it as plain content. Links nest: the
  // innermost one applies.
  IExtensionLinkCanvas = interface
    ['{515A1107-F4A0-4D43-8E38-6BC92CA52014}']
    procedure BeginLink(const Url: string);
    procedure EndLink;
  end;

  // A canvas that can tell where drawn text is spelled in the source, as a
  // formula knows for each of its glyphs. SourceStart counts from 0 in the
  // source of what is being drawn, and SourceLength is how much of it the text
  // was set from: \alpha for a single letter, for instance. Ascent and
  // Descent are the ink of the text above and below its baseline, tighter
  // than the font's line, which in a math font is several em tall. A canvas
  // without this interface draws the text as plain content.
  IExtensionSourceCanvas = interface
    ['{EE4D3D33-AAD3-4CF5-AEEF-2029B1F59D08}']
    procedure DrawSourceText(const TopLeft: TLayoutPointF; const Text: string; const Font: TMarkdownFontStyle;
      const Color: TLayoutColor; const SourceStart, SourceLength: Integer; const Ascent, Descent: Single);
  end;

  // What extensions keep for one viewer, each under its own name, so two
  // viewers that show the same text each keep their own: a section the reader
  // opened, a series switched off, a tab picked. The viewer and the
  // application read and write it as the block overrides do.
  IMarkdownExtensionData = interface
    ['{5EB6AEEC-16E5-43F0-8F5D-E581FBDC42F1}']
    function TryGetValue(const Name: string; out Value: IInterface): Boolean;
    procedure SetValue(const Name: string; const Value: IInterface);
  end;

  ILayoutBlockContext = interface
    ['{5E1A7C34-9B62-4D08-A5F1-72C0E4B36D91}']
    function GetMeasurer: ITextMeasurer;
    function GetTheme: TMarkdownTheme;
    function GetWidth: Single;
    function GetCanvas: IExtensionCanvas;
    function GetImageSizes: IMarkdownImageSizeProvider;
    function GetExtensionData: IMarkdownExtensionData;
    // Lays out a document of the extension's own, such as the content of a
    // box or a column, with the theme, the image sizes, the extension data and
    // the open and closed <details> sections of the layout around it. Its
    // sections have keys apart from those of the document, of other blocks
    // and of this block's other calls, made from the block's kind (with its
    // info string for a code block), which block of that kind it is, and
    // which call this is. Call it as often, and in the same order, on every
    // layout of the block. The result starts at 0, 0, the theme's padding
    // included.
    function LayoutNested(const Document: IMarkdownDocument; const Width: Single): IMarkdownDisplayList;
    // Adds what LayoutNested laid out to this block, moved by Left and Top.
    procedure AppendNested(const DisplayList: IMarkdownDisplayList; const Left, Top: Single);
    property Measurer: ITextMeasurer read GetMeasurer;
    property Theme: TMarkdownTheme read GetTheme;
    property Width: Single read GetWidth;
    property Canvas: IExtensionCanvas read GetCanvas;
    // The sizes of the images the viewer has loaded; nil outside a viewer.
    property ImageSizes: IMarkdownImageSizeProvider read GetImageSizes;
    // The data extensions keep for the viewer that lays out; nil outside a viewer.
    property ExtensionData: IMarkdownExtensionData read GetExtensionData;
  end;

  ILayoutBlockOverride = interface
    ['{A0D46F17-3C85-4E29-8B60-91F5D2A7C438}']
    function GetName: string;
    function Handles(const Node: IMarkdownNode): Boolean;
    // Draws the block with its top at Top and returns its height. x = 0 is the
    // left edge of the text column the block sits in, inside the indent of a
    // list item or a block quote, and Context.Width reaches to its right edge.
    function LayoutBlock(const Node: IMarkdownNode; const Top: Single; const Context: ILayoutBlockContext): Single;
    property Name: string read GetName;
  end;

  TLayoutBlockOverrideRegistry = class
  private
    type
      TRegistration = record
        Handler: ILayoutBlockOverride;
        Priority: Integer;
        Ordinal: Integer;
      end;
    class var
      FRegistrations: TArray<TRegistration>;
      FNextOrdinal: Integer;

  public
    class procedure Register(const Handler: ILayoutBlockOverride; const Priority: Integer);
    class function TryFind(const Node: IMarkdownNode; out Handler: ILayoutBlockOverride): Boolean;
    class function IsRegistered(const Name: string; const Priority: Integer): Boolean;
    class procedure Clear;
  end;

  TLayoutDocumentProcessorRegistry = class
  private
    type
      TRegistration = record
        Name: string;
        Processor: IMarkdownDocumentProcessor;
      end;
    class var
      FRegistrations: TArray<TRegistration>;
    class procedure RunProcessor(const Registration: TRegistration; const Document: IMarkdownDocument;
      const Errors: IMarkdownExtensionErrorSink);

  public
    // The name tells a host which extension failed.
    class procedure Register(const Name: string; const Processor: IMarkdownDocumentProcessor);
    // With Errors, a processor that raises is reported and skipped; without,
    // the exception reaches the caller.
    class procedure Process(const Document: IMarkdownDocument; const Errors: IMarkdownExtensionErrorSink = nil);
    class procedure Clear;
  end;

implementation

uses
  System.SysUtils;

class procedure TLayoutBlockOverrideRegistry.Register(const Handler: ILayoutBlockOverride; const Priority: Integer);
begin
  var Registration := Default(TRegistration);
  Registration.Handler := Handler;
  Registration.Priority := Priority;
  Registration.Ordinal := FNextOrdinal;
  Inc(FNextOrdinal);

  FRegistrations := FRegistrations + [Registration];
end;

class function TLayoutBlockOverrideRegistry.TryFind(const Node: IMarkdownNode;
  out Handler: ILayoutBlockOverride): Boolean;
begin
  Handler := nil;

  var BestIndex := -1;
  for var Index := 0 to High(FRegistrations) do
  begin
    if not FRegistrations[Index].Handler.Handles(Node) then
      Continue;

    const Wins = (BestIndex < 0) or (FRegistrations[Index].Priority > FRegistrations[BestIndex].Priority) or
      ((FRegistrations[Index].Priority = FRegistrations[BestIndex].Priority) and
      (FRegistrations[Index].Ordinal < FRegistrations[BestIndex].Ordinal));
    if Wins then
      BestIndex := Index;
  end;

  if BestIndex < 0 then
  begin
    Result := False;
    Exit;
  end;

  Handler := FRegistrations[BestIndex].Handler;
  Result := True;
end;

class function TLayoutBlockOverrideRegistry.IsRegistered(const Name: string; const Priority: Integer): Boolean;
begin
  for var Registration in FRegistrations do
  begin
    const IsMatch = ((Registration.Priority = Priority) and (Registration.Handler.Name = Name));
    if IsMatch then
      Exit(True);
  end;

  Result := False;
end;

class procedure TLayoutBlockOverrideRegistry.Clear;
begin
  FRegistrations := nil;
  FNextOrdinal := 0;
end;

class procedure TLayoutDocumentProcessorRegistry.Register(const Name: string;
  const Processor: IMarkdownDocumentProcessor);
begin
  var Registration := Default(TRegistration);
  Registration.Name := Name;
  Registration.Processor := Processor;

  FRegistrations := FRegistrations + [Registration];
end;

class procedure TLayoutDocumentProcessorRegistry.Process(const Document: IMarkdownDocument;
  const Errors: IMarkdownExtensionErrorSink);
begin
  if Document = nil then
    Exit;

  for var Registration in FRegistrations do
  begin
    RunProcessor(Registration, Document, Errors);
  end;
end;

// Extension code may fail on any input, so every exception counts.
class procedure TLayoutDocumentProcessorRegistry.RunProcessor(const Registration: TRegistration;
  const Document: IMarkdownDocument; const Errors: IMarkdownExtensionErrorSink);
begin
  try
    Registration.Processor.Process(Document);
  except
    on Error: Exception do
    begin
      if not Assigned(Errors) then
        raise;

      Errors.ExtensionFailed(Registration.Name, Error);
    end;
  end;
end;

class procedure TLayoutDocumentProcessorRegistry.Clear;
begin
  FRegistrations := nil;
end;

end.
