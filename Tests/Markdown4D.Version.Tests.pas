unit Markdown4D.Version.Tests;

interface

uses
  DUnitX.TestFramework;

type
  // The version is written in Markdown4D.Version and in every package spec.
  // A release that raises only the specs leaves TMarkdown.Version behind.
  [TestFixture]
  TMarkdownVersionTests = class
  private
    const
      VersionKey = 'version:';
    class function FindInRepository(const FileName: string): string;
    class function PackageVersion(const SpecPath: string): string;

  public
    [Test]
    [TestCase('Core', 'GDK.Markdown4D.Core.dspec')]
    [TestCase('VCL', 'GDK.Markdown4D.VCL.dspec')]
    [TestCase('FMX', 'GDK.Markdown4D.FMX.dspec')]
    procedure Version_PackageSpec_MatchesSpecVersion(const SpecFileName: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Markdown4D;

procedure TMarkdownVersionTests.Version_PackageSpec_MatchesSpecVersion(const SpecFileName: string);
begin
  const SpecPath = FindInRepository(SpecFileName);
  const Expected = PackageVersion(SpecPath);

  const Actual = TMarkdown.Version;

  Assert.AreEqual(Expected, Actual);
end;

// The suite runs from Tests\<Platform>\<Config>, so the specs in the
// repository root are found by walking up from the executable.
class function TMarkdownVersionTests.FindInRepository(const FileName: string): string;
begin
  const ExecutablePath = TPath.GetFullPath(ParamStr(0));
  var Directory := TPath.GetDirectoryName(ExecutablePath);

  while Directory <> '' do
  begin
    const Candidate = TPath.Combine(Directory, FileName);
    const Found = TFile.Exists(Candidate);
    if Found then
    begin
      Result := Candidate;
      Exit;
    end;

    const Parent = TPath.GetDirectoryName(Directory);
    const ReachedRoot = (Parent = Directory);
    if ReachedRoot then
      Break;

    Directory := Parent;
  end;

  const Message = Format('"%s" was not found searching upward from "%s"', [FileName, ExecutablePath]);
  Assert.Fail(Message);
end;

// The first "version:" line is the package's own; later ones belong to its
// dependencies.
class function TMarkdownVersionTests.PackageVersion(const SpecPath: string): string;
begin
  const Lines = TFile.ReadAllLines(SpecPath, TEncoding.UTF8);

  for var Line in Lines do
  begin
    const Trimmed = Line.Trim;
    const IsVersionLine = Trimmed.StartsWith(VersionKey);
    if IsVersionLine then
    begin
      const Value = Trimmed.Substring(VersionKey.Length);
      Result := Value.Trim;
      Exit;
    end;
  end;

  const Message = Format('"%s" has no "%s" line', [SpecPath, VersionKey]);
  Assert.Fail(Message);
end;

end.
