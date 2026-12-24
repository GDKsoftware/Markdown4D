unit Markdown4D.Viewer.ImageFileRead;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

// One image file read away from the thread that asked for it. Opening a file
// can wait on a network for as long as the system allows, so the read runs on
// a thread of its own that the program does not wait for when it ends, and the
// wait itself can be broken off.

interface

uses
  System.SysUtils,
  System.Classes;

type
  // Called on the reading thread once the read has ended, whichever way.
  TMarkdownImageFileReadFinished = reference to procedure(const WasRead: Boolean; const Data: TBytes);

  IMarkdownImageFileRead = interface
    ['{5B0E6C0D-6C0B-4B43-9E0E-6B1B4F5D2A91}']
    // Breaks off the read when it is waiting on the system. False when there
    // is nothing to break off: the read has ended, or the platform cannot
    // break one off.
    function Cancel: Boolean;
    function IsFinished: Boolean;
  end;

  TMarkdownImageFileRead = class(TInterfacedObject, IMarkdownImageFileRead)
  private
    const
      StateRunning = 0;
      StateFinished = 1;
    var
      FThreadHandle: THandle;
      FState: Integer;
    procedure Run(const FilePath: string; const MaxBytes: Integer; const OnFinished: TMarkdownImageFileReadFinished);
    procedure KeepHandleOf(const Thread: TThread);

  public
    class function Start(const FilePath: string; const MaxBytes: Integer; const OnFinished: TMarkdownImageFileReadFinished): IMarkdownImageFileRead;

    destructor Destroy; override;

    function Cancel: Boolean;
    function IsFinished: Boolean;
  end;

implementation

uses
{$IFDEF MSWINDOWS}
  Winapi.Windows,
{$ENDIF}
  System.SyncObjs,
  Markdown4D.Viewer.Shared;

{ TMarkdownImageFileRead }

class function TMarkdownImageFileRead.Start(const FilePath: string; const MaxBytes: Integer; const OnFinished: TMarkdownImageFileReadFinished): IMarkdownImageFileRead;
begin
  const FileRead = TMarkdownImageFileRead.Create;

  // The thread holds the read through the interface, so the read outlives
  // whoever started it for as long as the thread runs.
  const Held: IMarkdownImageFileRead = FileRead;
  const Thread = TThread.CreateAnonymousThread(
    procedure
    begin
      const Running = Held as TMarkdownImageFileRead;
      Running.Run(FilePath, MaxBytes, OnFinished);
    end);

  FileRead.KeepHandleOf(Thread);
  Thread.Start;

  Result := Held;
end;

destructor TMarkdownImageFileRead.Destroy;
begin
{$IFDEF MSWINDOWS}
  if FThreadHandle <> 0 then
    CloseHandle(FThreadHandle);
{$ENDIF}

  inherited Destroy;
end;

// The thread frees itself when it ends, so its own handle is not safe to use
// from outside. A second handle to the same thread stays valid until this
// object closes it.
procedure TMarkdownImageFileRead.KeepHandleOf(const Thread: TThread);
begin
{$IFDEF MSWINDOWS}
  const Process = GetCurrentProcess;
  if not DuplicateHandle(Process, Thread.Handle, Process, @FThreadHandle, 0, False, DUPLICATE_SAME_ACCESS) then
    FThreadHandle := 0;
{$ENDIF}
end;

procedure TMarkdownImageFileRead.Run(const FilePath: string; const MaxBytes: Integer; const OnFinished: TMarkdownImageFileReadFinished);
begin
  var Data: TBytes;
  var WasRead := False;
  try
    WasRead := TMarkdownViewerShared.TryReadImageFile(FilePath, MaxBytes, Data);
  finally
    TInterlocked.Exchange(FState, StateFinished);
    OnFinished(WasRead, Data);
  end;
end;

function TMarkdownImageFileRead.Cancel: Boolean;
begin
{$IFDEF MSWINDOWS}
  Result := (FThreadHandle <> 0) and (not IsFinished);
  if Result then
    CancelSynchronousIo(FThreadHandle);
{$ELSE}
  Result := False;
{$ENDIF}
end;

function TMarkdownImageFileRead.IsFinished: Boolean;
begin
  Result := (TInterlocked.CompareExchange(FState, StateFinished, StateFinished) = StateFinished);
end;

end.
