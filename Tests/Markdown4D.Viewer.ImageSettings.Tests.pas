unit Markdown4D.Viewer.ImageSettings.Tests;

{$SCOPEDENUMS ON}

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TViewerImageSettingsTests = class
  private
    const
      DefaultMaxBytes = 8 * 1024 * 1024;
      DocumentFolder = 'C:\docs\project';
      NetworkDocumentFolder = '\\host.invalid\share\docs';
      NoFolder = '';
      NoBaseUrl = '';

  public
    [Test]
    procedure Create_NewSettings_AllowsRemoteWithinDefaultBound;

    [Test]
    procedure Assign_PopulatedSettings_CopiesEveryField;

    [Test]
    [TestCase('Relative path', 'logo.png')]
    [TestCase('Parent segments collapse', 'sub\..\logo.png')]
    procedure ResolveImageUrl_UnrestrictedOverload_ResolvesAgainstDocumentFolder(const Source: string);

    [Test]
    [TestCase('Restricted and escaping fails', '..\..\Windows\win.ini,,True,False,')]
    [TestCase('Restricted and inside folder succeeds', 'images\logo.png,,True,True,C:\docs\project\images\logo.png')]
    [TestCase('Restricted and sibling folder prefix fails', '..\project-private\logo.png,,True,False,')]
    [TestCase('Unrestricted and escaping succeeds', '..\other\logo.png,,False,True,C:\docs\other\logo.png')]
    [TestCase('Remote source is left alone', 'https://example.com/logo.png,,True,True,https://example.com/logo.png')]
    [TestCase('Local base url escaping while restricted fails', 'logo.png,C:\elsewhere,True,False,')]
    [TestCase('Local base url inside folder while restricted succeeds', 'logo.png,C:\docs\project\images,True,True,C:\docs\project\images\logo.png')]
    [TestCase('Remote base url while restricted is left alone', 'logo.png,https://example.com/img/,True,True,https://example.com/img/logo.png')]
    procedure ResolveImageUrl_RestrictedOverload_ResolvesOrFailsAsExpected(const Source, BaseUrl: string; const Restrict, ExpectedResolved: Boolean; const ExpectedUrl: string);

    [Test]
    [TestCase('Backslashes', '\\host.invalid\share\logo.png')]
    [TestCase('Forward slashes', '//host.invalid/share/logo.png')]
    [TestCase('Mixed slashes', '\/host.invalid/share/logo.png')]
    [TestCase('Mixed slashes the other way', '/\host.invalid\share\logo.png')]
    [TestCase('Long path prefix', '\\?\UNC\host.invalid\share\logo.png')]
    [TestCase('Device prefix', '\\.\UNC\host.invalid\share\logo.png')]
    [TestCase('Object manager prefix', '\??\UNC\host.invalid\share\logo.png')]
    [TestCase('Long path prefix on a drive', '\\?\C:\docs\project\logo.png')]
    [TestCase('Unsupported segment', '//host.invalid/share/a://../logo.png')]
    procedure ResolveImageUrl_NetworkPath_IsRefusedUnlessAllowed(const Source: string);

    [Test]
    [TestCase('Backslashes', '\\host.invalid\share\logo.png')]
    [TestCase('Forward slashes', '//host.invalid/share/logo.png')]
    procedure ResolveImageUrl_NetworkPathWhenAllowed_Resolves(const Source: string);

    [Test]
    [TestCase('Inside the folder', 'images\logo.png,True')]
    [TestCase('Full path inside the folder', '//host.invalid/share/docs/logo.png,True')]
    [TestCase('Leaving the folder', '..\other\logo.png,False')]
    [TestCase('Another share', '//host.invalid/other/logo.png,False')]
    [TestCase('Another machine', '//other.invalid/share/docs/logo.png,False')]
    [TestCase('Stream inside a file', 'images\logo.png:stream,False')]
    procedure ResolveImageUrl_DocumentOnTheNetwork_OpensOnlyItsOwnFolder(const Source: string; const ExpectedResolved: Boolean);

    [Test]
    [TestCase('Doubled separator after the drive', 'C://Windows/win.ini')]
    [TestCase('Forward slashes leaving the folder', 'C:/docs/project/../../Windows/win.ini')]
    [TestCase('Absolute path elsewhere', 'C:\Windows\win.ini')]
    [TestCase('Root of the current drive', '\Windows\win.ini')]
    [TestCase('Colon inside the path', 'images/a://logo.png')]
    [TestCase('Stream inside a file', 'images/logo.png:stream')]
    procedure ResolveImageUrl_RestrictedAndOutsideTheFolder_Fails(const Source: string);

    [Test]
    procedure ResolveImageUrl_ColonSegmentThatResolvesAway_StaysInsideTheFolder;

    [Test]
    procedure TryReadImageFile_FileThatCannotBeRead_ReportsFalse;

    [Test]
    [TestCase('Refused by default', 'False')]
    [TestCase('Resolved when allowed', 'True')]
    procedure ResolveImageUrl_RelativePathFromADeviceWorkingFolder_FollowsAllowNetworkPaths(const AllowNetworkPaths: Boolean);

    [Test]
    [TestCase('Relative path', 'logo.png')]
    [TestCase('Absolute path', 'C:\docs\project\logo.png')]
    procedure ResolveImageUrl_RestrictedWithoutAnyFolder_Fails(const Source: string);

    [Test]
    procedure ResolveImageUrl_AbsolutePathWithForwardSlashes_BecomesCanonical;

    [Test]
    [TestCase('Unrestricted', 'False')]
    [TestCase('Restricted to the document folder', 'True')]
    procedure ResolveImageUrl_AbsolutePathLongerThanMaxPath_StillResolves(const Restrict: Boolean);

    [Test]
    [TestCase('File address', 'file://host.invalid/share/logo.png,True')]
    [TestCase('File address with an empty host', 'file:////host.invalid/share/logo.png,True')]
    [TestCase('Data address', 'data:image/png;base64,True')]
    [TestCase('Web address', 'https://example.com/logo.png,True')]
    [TestCase('Drive with a backslash', 'C:\docs\logo.png,False')]
    [TestCase('Drive with slashes', 'C://docs/logo.png,False')]
    [TestCase('Relative path', 'images/logo.png,False')]
    [TestCase('Colon further on', 'images/a:b.png,False')]
    [TestCase('Empty', ',False')]
    procedure HasUrlScheme_Address_TellsAddressesFromPaths(const Address: string; const ExpectedScheme: Boolean);

    [Test]
    [TestCase('File address', 'file://host.invalid/share/logo.png')]
    [TestCase('File address with an empty host', 'file:////host.invalid/share/logo.png')]
    procedure ResolveImageUrl_AddressWithAScheme_IsNotTurnedIntoAPath(const Source: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Markdown4D.Viewer.ImageSettings,
  Markdown4D.Viewer.Shared;

procedure TViewerImageSettingsTests.Create_NewSettings_AllowsRemoteWithinDefaultBound;
begin
  const Settings = TMarkdownViewerImageSettings.Create;
  try
    Assert.IsTrue(Settings.AllowRemote, 'Remote images stay enabled by default');
    Assert.AreEqual(DefaultMaxBytes, Settings.MaxBytes);
    Assert.IsFalse(Settings.RestrictToDocumentFolder, 'Local paths are unrestricted by default');
    Assert.IsFalse(Settings.AllowNetworkPaths, 'Paths on another machine are refused by default');
    Assert.IsFalse(Settings.LoadFilesInBackground, 'Files on this machine are read while the text is set by default');
  finally
    Settings.Free;
  end;
end;

procedure TViewerImageSettingsTests.Assign_PopulatedSettings_CopiesEveryField;
begin
  const Source = TMarkdownViewerImageSettings.Create;
  try
    Source.BaseUrl := 'https://example.com/img/';
    Source.AllowRemote := False;
    Source.MaxBytes := 1024;
    Source.RestrictToDocumentFolder := True;
    Source.AllowNetworkPaths := True;
    Source.LoadFilesInBackground := True;

    const Target = TMarkdownViewerImageSettings.Create;
    try
      Target.Assign(Source);

      Assert.AreEqual(Source.BaseUrl, Target.BaseUrl);
      Assert.AreEqual(Source.AllowRemote, Target.AllowRemote);
      Assert.AreEqual(Source.MaxBytes, Target.MaxBytes);
      Assert.AreEqual(Source.RestrictToDocumentFolder, Target.RestrictToDocumentFolder);
      Assert.AreEqual(Source.AllowNetworkPaths, Target.AllowNetworkPaths);
      Assert.AreEqual(Source.LoadFilesInBackground, Target.LoadFilesInBackground);
    finally
      Target.Free;
    end;
  finally
    Source.Free;
  end;
end;

procedure TViewerImageSettingsTests.ResolveImageUrl_UnrestrictedOverload_ResolvesAgainstDocumentFolder(const Source: string);
begin
  var Url: string;
  const Resolved = TMarkdownViewerShared.TryResolveImageUrl(Source, '', DocumentFolder, Url);

  Assert.IsTrue(Resolved);
  Assert.AreEqual(TPath.Combine(DocumentFolder, 'logo.png'), Url);
end;

// "C:\docs\project-private" starts with "C:\docs\project" as text but is a
// different folder, so the check has to compare on the separator. A base that
// names a folder resolves to a path like any other, so the document folder
// restriction applies to it as well. Every failure path leaves Url empty.
procedure TViewerImageSettingsTests.ResolveImageUrl_RestrictedOverload_ResolvesOrFailsAsExpected(const Source, BaseUrl: string; const Restrict, ExpectedResolved: Boolean; const ExpectedUrl: string);
begin
  var Url: string;
  const Resolved = TMarkdownViewerShared.TryResolveImageUrl(Source, BaseUrl, DocumentFolder, Restrict, Url);

  Assert.AreEqual(ExpectedResolved, Resolved);
  Assert.AreEqual(ExpectedUrl, Url);
end;

// None of these names a machine that exists: the outcome is decided on the
// text of the path.
procedure TViewerImageSettingsTests.ResolveImageUrl_NetworkPath_IsRefusedUnlessAllowed(const Source: string);
begin
  var Url: string;
  const Resolved = TMarkdownViewerShared.TryResolveImageUrl(Source, NoBaseUrl, DocumentFolder, False, False, Url);

  Assert.IsFalse(Resolved);
  Assert.AreEqual('', Url);
end;

procedure TViewerImageSettingsTests.ResolveImageUrl_NetworkPathWhenAllowed_Resolves(const Source: string);
begin
  var Url: string;
  const Resolved = TMarkdownViewerShared.TryResolveImageUrl(Source, NoBaseUrl, DocumentFolder, False, True, Url);

  Assert.IsTrue(Resolved);
  Assert.AreEqual('\\host.invalid\share\logo.png', Url);
end;

procedure TViewerImageSettingsTests.ResolveImageUrl_DocumentOnTheNetwork_OpensOnlyItsOwnFolder(const Source: string; const ExpectedResolved: Boolean);
begin
  var Url: string;
  const Resolved = TMarkdownViewerShared.TryResolveImageUrl(Source, NoBaseUrl, NetworkDocumentFolder, False, False, Url);

  Assert.AreEqual(ExpectedResolved, Resolved);
end;

procedure TViewerImageSettingsTests.ResolveImageUrl_RestrictedAndOutsideTheFolder_Fails(const Source: string);
begin
  var Url: string;
  const Resolved = TMarkdownViewerShared.TryResolveImageUrl(Source, NoBaseUrl, DocumentFolder, True, Url);

  Assert.IsFalse(Resolved);
  Assert.AreEqual('', Url);
end;

procedure TViewerImageSettingsTests.ResolveImageUrl_ColonSegmentThatResolvesAway_StaysInsideTheFolder;
begin
  var Url: string;
  const Resolved = TMarkdownViewerShared.TryResolveImageUrl('images/a://../../logo.png', NoBaseUrl, DocumentFolder, True, Url);

  Assert.IsTrue(Resolved);
  Assert.AreEqual(TPath.Combine(DocumentFolder, 'logo.png'), Url);
end;

// A path without a root is opened from the working folder, so that folder
// decides whether it reaches a device. The device namespace stands in for a
// share here, and it names a folder on this machine.
procedure TViewerImageSettingsTests.ResolveImageUrl_RelativePathFromADeviceWorkingFolder_FollowsAllowNetworkPaths(const AllowNetworkPaths: Boolean);
begin
  const NoDocumentFolder = '';
  const DeviceNamespace = '\\?\';
  const WorkingFolderBefore = GetCurrentDir;
  const Folder = TPath.Combine(TPath.GetTempPath, TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Folder);
  try
    const IsInDeviceFolder = SetCurrentDir(DeviceNamespace + Folder);

    var Url: string;
    const Resolved = TMarkdownViewerShared.TryResolveImageUrl('logo.png', NoBaseUrl, NoDocumentFolder, False, AllowNetworkPaths, Url);

    Assert.IsTrue(IsInDeviceFolder, 'The working folder must be the one in the device namespace');
    Assert.AreEqual(AllowNetworkPaths, Resolved);
  finally
    SetCurrentDir(WorkingFolderBefore);
    TDirectory.Delete(Folder);
  end;
end;

procedure TViewerImageSettingsTests.TryReadImageFile_FileThatCannotBeRead_ReportsFalse;
begin
  const MissingFile = TPath.Combine(TPath.Combine(TPath.GetTempPath, TPath.GetGUIDFileName), 'logo.png');

  const NoByteBound = 0;

  var Data: TBytes;
  Assert.IsFalse(TMarkdownViewerShared.TryReadImageFile(MissingFile, NoByteBound, Data));
  Assert.IsFalse(TMarkdownViewerShared.TryReadImageFile(MissingFile + ':stream', NoByteBound, Data));
end;

procedure TViewerImageSettingsTests.ResolveImageUrl_RestrictedWithoutAnyFolder_Fails(const Source: string);
begin
  var Url: string;
  const Resolved = TMarkdownViewerShared.TryResolveImageUrl(Source, NoBaseUrl, NoFolder, True, Url);

  Assert.IsFalse(Resolved);
  Assert.AreEqual('', Url);
end;

procedure TViewerImageSettingsTests.ResolveImageUrl_AbsolutePathWithForwardSlashes_BecomesCanonical;
begin
  var Url: string;
  const Resolved = TMarkdownViewerShared.TryResolveImageUrl('C://docs/project/images/../logo.png', NoBaseUrl, DocumentFolder, True, Url);

  Assert.IsTrue(Resolved);
  Assert.AreEqual(TPath.Combine(DocumentFolder, 'logo.png'), Url);
end;

procedure TViewerImageSettingsTests.ResolveImageUrl_AbsolutePathLongerThanMaxPath_StillResolves(const Restrict: Boolean);
begin
  const MaxPathLength = 260;
  const SegmentLength = 100;
  const SegmentCount = 4;
  var LongPath := DocumentFolder;
  for var Index := 1 to SegmentCount do
  begin
    LongPath := TPath.Combine(LongPath, StringOfChar('a', SegmentLength));
  end;
  LongPath := TPath.Combine(LongPath, 'logo.png');

  var Url: string;
  const Resolved = TMarkdownViewerShared.TryResolveImageUrl(LongPath, NoBaseUrl, DocumentFolder, Restrict, Url);

  const IsLongerThanMaxPath = (Length(LongPath) > MaxPathLength);
  Assert.IsTrue(IsLongerThanMaxPath);
  Assert.IsTrue(Resolved);
  Assert.AreEqual(LongPath, Url);
end;

procedure TViewerImageSettingsTests.HasUrlScheme_Address_TellsAddressesFromPaths(const Address: string; const ExpectedScheme: Boolean);
begin
  Assert.AreEqual(ExpectedScheme, TMarkdownViewerShared.HasUrlScheme(Address));
end;

// The viewer hands an address with a scheme to the application or to the
// downloader, and never opens it as a file.
procedure TViewerImageSettingsTests.ResolveImageUrl_AddressWithAScheme_IsNotTurnedIntoAPath(const Source: string);
begin
  var Url: string;
  const Resolved = TMarkdownViewerShared.TryResolveImageUrl(Source, NoBaseUrl, DocumentFolder, True, Url);

  Assert.IsTrue(Resolved);
  Assert.AreEqual(Source, Url);
  Assert.IsTrue(TMarkdownViewerShared.HasUrlScheme(Url));
end;

end.
