unit Markdown4D.Viewer.ImageSettings;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

// What a viewer may do with the image destinations a document names: whether a
// remote address may be fetched at all, how large a single response may grow,
// whether a path may leave the folder the document came from, and whether a
// path may name another machine.
// Shared by the VCL and FMX viewers so both offer the same switches; each
// viewer republishes the type under its own unit for existing callers.

interface

uses
  System.Classes;

type
  TMarkdownViewerImageSettings = class(TPersistent)
  private
    const
      DefaultMaxBytes = 8 * 1024 * 1024;
    var
      FBaseUrl: string;
      FAllowRemote: Boolean;
      FMaxBytes: Integer;
      FRestrictToDocumentFolder: Boolean;
      FAllowNetworkPaths: Boolean;
      FLoadFilesInBackground: Boolean;

  public
    constructor Create;
    procedure Assign(Source: TPersistent); override;

  published
    property BaseUrl: string read FBaseUrl write FBaseUrl;
    // Whether http and https destinations may be fetched. Opening a document
    // tells every host it names that the document was read, so an application
    // showing documents it did not write may want this off, or may want to
    // decide per address through the viewer's OnRemoteImageRequest event.
    property AllowRemote: Boolean read FAllowRemote write FAllowRemote default True;
    // Upper bound on one downloaded image. Without it a response claiming to be
    // an image can grow until memory runs out. Zero removes the bound.
    property MaxBytes: Integer read FMaxBytes write FMaxBytes default DefaultMaxBytes;
    // Keeps every image path inside the document's own folder, or inside the
    // folder BaseUrl names when the text did not come from a file, so a
    // destination such as "..\..\..\secrets.png" or an absolute path resolves
    // to nothing. Without either folder no local image loads while this is set.
    property RestrictToDocumentFolder: Boolean read FRestrictToDocumentFolder write FRestrictToDocumentFolder default False;
    // Whether an image path may name another machine or a device, such as
    // "\\server\share\logo.png" or "//server/share/logo.png". Windows connects
    // to that machine as the signed-in user the moment the path is looked at,
    // so this is off unless the application turns it on. A path inside the
    // folder of the loaded document or inside BaseUrl loads either way.
    property AllowNetworkPaths: Boolean read FAllowNetworkPaths write FAllowNetworkPaths default False;
    // Whether an image file on this machine is read away from the main thread
    // and arrives later, the way a downloaded image does. Off, the file is
    // read while the text is set, so the layout knows its size at once. On, a
    // slow drive does not hold up the application, and the viewer's
    // PendingImageCount and OnImagesLoaded tell when every image is in. A
    // file on another machine is read that way whatever this says.
    property LoadFilesInBackground: Boolean read FLoadFilesInBackground write FLoadFilesInBackground default False;
  end;

implementation

constructor TMarkdownViewerImageSettings.Create;
begin
  inherited Create;

  FAllowRemote := True;
  FMaxBytes := DefaultMaxBytes;
end;

procedure TMarkdownViewerImageSettings.Assign(Source: TPersistent);
begin
  if not (Source is TMarkdownViewerImageSettings) then
  begin
    inherited Assign(Source);
    Exit;
  end;

  const Other = TMarkdownViewerImageSettings(Source);
  FBaseUrl := Other.FBaseUrl;
  FAllowRemote := Other.FAllowRemote;
  FMaxBytes := Other.FMaxBytes;
  FRestrictToDocumentFolder := Other.FRestrictToDocumentFolder;
  FAllowNetworkPaths := Other.FAllowNetworkPaths;
  FLoadFilesInBackground := Other.FLoadFilesInBackground;
end;

end.
