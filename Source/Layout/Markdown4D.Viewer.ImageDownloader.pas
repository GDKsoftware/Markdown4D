unit Markdown4D.Viewer.ImageDownloader;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Markdown4D.Viewer.Lifetime,
  Markdown4D.Viewer.ImageFileRead;

type
  TMarkdownImageDownloadCompleted = reference to procedure(const Source: string; const Data: TBytes);

  TMarkdownImageDownloadFailed = reference to procedure(const Source: string);

  // Decides whether one address may be fetched. Every hop of a redirect chain
  // is offered here, so a destination reached through a redirect faces the same
  // judgement as the one written in the document.
  TMarkdownImageAddressAllowed = reference to function(const Url: string): Boolean;

  TMarkdownImageDownloader = class
  private
    const
      MaxConcurrentDownloads = 4;
      MaxRedirects = 5;
      ConnectionTimeoutMilliseconds = 10000;
      ResponseTimeoutMilliseconds = 30000;
      HttpStatusOk = 200;
      RedirectStatusCodes: array[0..4] of Integer = (301, 302, 303, 307, 308);
      LocationHeaderName = 'Location';
      SchemeSeparator = '://';
      SchemeRelativePrefix = '//';
      PathSeparator = '/';
      StopWaitMilliseconds = 500;
      StopPollMilliseconds = 10;
    type
      TFetchStatus = (Succeeded, Failed, Redirected);
      TFetchResult = record
        Status: TFetchStatus;
        Data: TBytes;
        Location: string;
      end;
      TPendingDownload = record
        Source: string;
        Url: string;
        MaxBytes: Integer;
        HopsLeft: Integer;
        IsFile: Boolean;
      end;
    var
      FLifetime: IMarkdownViewerLifetime;
      FGeneration: Integer;
      FActiveCount: Integer;
      FQueue: TQueue<TPendingDownload>;
      FFileReads: TList<IMarkdownImageFileRead>;
      FOnCompleted: TMarkdownImageDownloadCompleted;
      FOnFailed: TMarkdownImageDownloadFailed;
      FOnAddressAllowed: TMarkdownImageAddressAllowed;
    procedure PumpQueue;
    procedure BeginDownload(const Pending: TPendingDownload);
    procedure BeginFetch(const Pending: TPendingDownload);
    procedure BeginFileRead(const Pending: TPendingDownload);
    procedure ForgetFinishedFileReads;
    function CancelFileReads: Boolean;
    procedure StopFileReads;
    class function TryFetch(const Url: string; const MaxBytes: Integer;
      const Lifetime: IMarkdownViewerLifetime): TFetchResult;
    class function IsRedirect(const StatusCode: Integer): Boolean;
    class function IsHttpAddress(const Url: string): Boolean;
    class function ResolvedLocation(const BaseUrl, Location: string): string;
    procedure HandleDownloadResult(const Generation: Integer; const Pending: TPendingDownload;
      const Fetch: TFetchResult);
    procedure FollowRedirect(const Pending: TPendingDownload; const Location: string);

  public
    constructor Create(const OnCompleted: TMarkdownImageDownloadCompleted;
      const OnFailed: TMarkdownImageDownloadFailed);
    destructor Destroy; override;
    procedure Download(const Source, Url: string; const MaxBytes: Integer = 0);
    // Reads a file away from the calling thread and reports it the way a
    // download is reported. Opening a file on another machine can wait on the
    // network for as long as a download can; such a wait is broken off when
    // the read is no longer wanted.
    procedure ReadFile(const Source, FilePath: string; const MaxBytes: Integer);
    procedure CancelPending;
    // Left unassigned, a redirect is followed as long as it stays on http or
    // https. Assign it to keep the host's own judgement in charge of every hop.
    property OnAddressAllowed: TMarkdownImageAddressAllowed read FOnAddressAllowed write FOnAddressAllowed;
  end;

implementation

uses
  System.Classes,
  System.Threading,
  System.Net.URLClient,
  System.Net.HttpClient,
  System.Diagnostics,
  Markdown4D.Defines;

constructor TMarkdownImageDownloader.Create(const OnCompleted: TMarkdownImageDownloadCompleted;
  const OnFailed: TMarkdownImageDownloadFailed);
begin
  inherited Create;

  FLifetime := TMarkdownViewerLifetime.Create;
  FQueue := TQueue<TPendingDownload>.Create;
  FFileReads := TList<IMarkdownImageFileRead>.Create;
  FOnCompleted := OnCompleted;
  FOnFailed := OnFailed;
end;

destructor TMarkdownImageDownloader.Destroy;
begin
  FLifetime.Shutdown;
  StopFileReads;
  FFileReads.Free;
  FQueue.Free;

  inherited Destroy;
end;

procedure TMarkdownImageDownloader.Download(const Source, Url: string; const MaxBytes: Integer);
begin
  var Pending := Default(TPendingDownload);
  Pending.Source := Source;
  Pending.Url := Url;
  Pending.MaxBytes := MaxBytes;
  Pending.HopsLeft := MaxRedirects;
  FQueue.Enqueue(Pending);

  PumpQueue;
end;

procedure TMarkdownImageDownloader.ReadFile(const Source, FilePath: string; const MaxBytes: Integer);
begin
  var Pending := Default(TPendingDownload);
  Pending.Source := Source;
  Pending.Url := FilePath;
  Pending.MaxBytes := MaxBytes;
  Pending.IsFile := True;
  FQueue.Enqueue(Pending);

  PumpQueue;
end;

procedure TMarkdownImageDownloader.CancelPending;
begin
  Inc(FGeneration);
  FQueue.Clear;
  CancelFileReads;
end;

procedure TMarkdownImageDownloader.PumpQueue;
begin
  while (FActiveCount < MaxConcurrentDownloads) and (FQueue.Count > 0) do
  begin
    BeginDownload(FQueue.Dequeue);
  end;
end;

procedure TMarkdownImageDownloader.BeginDownload(const Pending: TPendingDownload);
begin
  Inc(FActiveCount);

  if Pending.IsFile then
    BeginFileRead(Pending)
  else
    BeginFetch(Pending);
end;

procedure TMarkdownImageDownloader.BeginFetch(const Pending: TPendingDownload);
begin
  const Lifetime = FLifetime;
  const Generation = FGeneration;
  const Request = Pending;
  TTask.Run(
    procedure
    begin
      var Fetch := Default(TFetchResult);
      Fetch.Status := TFetchStatus.Failed;
      try
        Fetch := TryFetch(Request.Url, Request.MaxBytes, Lifetime);
      finally
        // The result has to be reported even when the fetch failed in a way
        // TryFetch does not handle, otherwise the active count never drops and
        // the queue stalls for the lifetime of the viewer.
        TThread.Queue(nil,
          procedure
          begin
            if Lifetime.IsAlive then
              HandleDownloadResult(Generation, Request, Fetch);
          end);
      end;
    end);
end;

// A file is read on a thread of its own instead of on the shared pool: a
// program waits for the pool when it ends, and a read that waits on a network
// would keep it from ending for as long as the system waits.
procedure TMarkdownImageDownloader.BeginFileRead(const Pending: TPendingDownload);
begin
  const Lifetime = FLifetime;
  const Generation = FGeneration;
  const Request = Pending;

  const FileRead = TMarkdownImageFileRead.Start(Request.Url, Request.MaxBytes,
    procedure(const WasRead: Boolean; const Data: TBytes)
    begin
      var Fetch := Default(TFetchResult);
      Fetch.Status := TFetchStatus.Failed;
      if WasRead then
      begin
        Fetch.Data := Data;
        Fetch.Status := TFetchStatus.Succeeded;
      end;

      TThread.Queue(nil,
        procedure
        begin
          if not Lifetime.IsAlive then
            Exit;

          ForgetFinishedFileReads;
          HandleDownloadResult(Generation, Request, Fetch);
        end);
    end);

  FFileReads.Add(FileRead);
end;

procedure TMarkdownImageDownloader.ForgetFinishedFileReads;
begin
  for var Index := FFileReads.Count - 1 downto 0 do
  begin
    if FFileReads[Index].IsFinished then
      FFileReads.Delete(Index);
  end;
end;

// True when a read that is still running could be asked to stop.
function TMarkdownImageDownloader.CancelFileReads: Boolean;
begin
  Result := False;

  for var FileRead in FFileReads do
  begin
    if FileRead.Cancel then
      Result := True;
  end;
end;

// A read that had not reached the system yet when it was cancelled misses the
// cancel, so it is repeated for a short while, and only as long as there is a
// read that can be broken off. A read that is still running after that is
// left to end on its own; nothing waits for it.
procedure TMarkdownImageDownloader.StopFileReads;
begin
  const Watch = TStopwatch.StartNew;

  while CancelFileReads do
  begin
    const WaitedLongEnough = (Watch.ElapsedMilliseconds >= StopWaitMilliseconds);
    if WaitedLongEnough then
      Break;

    Sleep(StopPollMilliseconds);
  end;
end;

class function TMarkdownImageDownloader.TryFetch(const Url: string; const MaxBytes: Integer;
  const Lifetime: IMarkdownViewerLifetime): TFetchResult;
begin
  Result := Default(TFetchResult);
  Result.Status := TFetchStatus.Failed;

  try
    const Client = THTTPClient.Create;
    try
      Client.ConnectionTimeout := ConnectionTimeoutMilliseconds;
      Client.ResponseTimeout := ResponseTimeoutMilliseconds;
      // Redirects are followed by the caller instead, so the address policy
      // gets to judge every hop rather than only the first.
      Client.HandleRedirects := False;
      Client.ReceiveDataCallback :=
        procedure(const Sender: TObject; ContentLength, ReadCount: Int64; var ShouldAbort: Boolean)
        begin
          // A response is free to lie about its length or to declare none at
          // all, so both the announced size and what actually arrived are held
          // against the bound.
          const ExceedsBound = (MaxBytes > 0) and ((ContentLength > MaxBytes) or (ReadCount > MaxBytes));

          ShouldAbort := ExceedsBound or (not Lifetime.IsAlive);
        end;

      const Content = TBytesStream.Create;
      try
        const Response = Client.Get(Url, Content);

        if IsRedirect(Response.StatusCode) then
        begin
          Result.Location := Response.HeaderValue[LocationHeaderName];
          if Result.Location <> '' then
            Result.Status := TFetchStatus.Redirected;
          Exit;
        end;

        const WithinBound = (MaxBytes <= 0) or (Content.Size <= MaxBytes);
        const IsUsable = (Response.StatusCode = HttpStatusOk) and (Content.Size > 0) and WithinBound;
        if not IsUsable then
          Exit;

        Result.Data := Copy(Content.Bytes, 0, Content.Size);
        Result.Status := TFetchStatus.Succeeded;
      finally
        Content.Free;
      end;
    finally
      Client.Free;
    end;
  except
    // An address out of a document is an outside boundary: whatever the network
    // stack, the stream or the decoder raises here is one failed image, never a
    // lost background task.
    on Exception do
    begin
      Result.Data := nil;
      Result.Status := TFetchStatus.Failed;
    end;
  end;
end;

class function TMarkdownImageDownloader.IsRedirect(const StatusCode: Integer): Boolean;
begin
  for var Code in RedirectStatusCodes do
  begin
    if Code = StatusCode then
    begin
      Result := True;
      Exit;
    end;
  end;

  Result := False;
end;

class function TMarkdownImageDownloader.IsHttpAddress(const Url: string): Boolean;
begin
  Result := Url.StartsWith(HttpSchemePrefix, True) or Url.StartsWith(HttpsSchemePrefix, True);
end;

// Resolves what a Location header may abbreviate: a full address, one that
// borrows the scheme, one rooted at the host, or one relative to the folder of
// the address just requested.
class function TMarkdownImageDownloader.ResolvedLocation(const BaseUrl, Location: string): string;
begin
  if Location.Contains(SchemeSeparator) then
  begin
    Result := Location;
    Exit;
  end;

  const SchemeEnd = BaseUrl.IndexOf(SchemeSeparator);
  if SchemeEnd < 0 then
  begin
    Result := '';
    Exit;
  end;

  if Location.StartsWith(SchemeRelativePrefix) then
  begin
    Result := BaseUrl.Substring(0, SchemeEnd + 1) + Location;
    Exit;
  end;

  const HostStart = SchemeEnd + Length(SchemeSeparator);
  var HostEnd := BaseUrl.IndexOf(PathSeparator, HostStart);
  if HostEnd < 0 then
    HostEnd := BaseUrl.Length;

  if Location.StartsWith(PathSeparator) then
  begin
    Result := BaseUrl.Substring(0, HostEnd) + Location;
    Exit;
  end;

  const LastSeparator = BaseUrl.LastIndexOf(PathSeparator);
  if LastSeparator < HostEnd then
  begin
    Result := BaseUrl.Substring(0, HostEnd) + PathSeparator + Location;
    Exit;
  end;

  Result := BaseUrl.Substring(0, LastSeparator + 1) + Location;
end;

procedure TMarkdownImageDownloader.HandleDownloadResult(const Generation: Integer;
  const Pending: TPendingDownload; const Fetch: TFetchResult);
begin
  Dec(FActiveCount);

  const IsCurrent = (Generation = FGeneration);
  if IsCurrent then
  begin
    case Fetch.Status of
      TFetchStatus.Succeeded:
        FOnCompleted(Pending.Source, Fetch.Data);
      TFetchStatus.Redirected:
        FollowRedirect(Pending, Fetch.Location);
    else
      FOnFailed(Pending.Source);
    end;
  end;

  PumpQueue;
end;

// Runs on the thread that started the download, so the host's own judgement is
// asked where it expects to be asked.
procedure TMarkdownImageDownloader.FollowRedirect(const Pending: TPendingDownload; const Location: string);
begin
  const Target = ResolvedLocation(Pending.Url, Location);

  const Refused = (Pending.HopsLeft <= 0) or (not IsHttpAddress(Target)) or
    (Assigned(FOnAddressAllowed) and not FOnAddressAllowed(Target));
  if Refused then
  begin
    FOnFailed(Pending.Source);
    Exit;
  end;

  var Next := Pending;
  Next.Url := Target;
  Next.HopsLeft := Pending.HopsLeft - 1;
  FQueue.Enqueue(Next);
end;

end.
