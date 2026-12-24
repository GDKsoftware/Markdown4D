unit Markdown4D.Parser.Incremental.Tests;

{$SCOPEDENUMS ON}

interface

uses
  DUnitX.TestFramework,
  Markdown4D.Defines,
  Markdown4D.Extensions.Interfaces,
  Markdown4D.Parser.Interfaces,
  Markdown4D.Parser.Spec.Corpus;

type
  [TestFixture]
  TIncrementalEquivalenceTests = class
  private
    type
      TMutationState = record
        Content: string;
        Seed: Cardinal;
      end;
      TEquivalenceMode = (Streaming, Mutations);
    const
      InsertedMarker = '**x**';
      ReplacementMarker = '`y`';
      MaxChunkLength = 8;
      LcgMultiplier: UInt64 = 1664525;
      LcgIncrement: UInt64 = 1013904223;
      LcgMask: UInt64 = $FFFFFFFF;
    var
      FCommonMarkExamples: TArray<TSpecExample>;
      FGfmExamples: TArray<TSpecExample>;
    class procedure AssertSection(const Examples: TArray<TSpecExample>; const Section: string; const Dialect: TMarkdownDialect; const Mode: TEquivalenceMode);
    class function TryExample(const Example: TSpecExample; const Dialect: TMarkdownDialect; const Mode: TEquivalenceMode; out FailureDetail: string): Boolean;
    class function TryStreamingExample(const Example: TSpecExample; const Dialect: TMarkdownDialect; out FailureDetail: string): Boolean;
    class function TryMutationExample(const Example: TSpecExample; const Dialect: TMarkdownDialect; out FailureDetail: string): Boolean;
    class function CheckFullParseMatchesSpec(const Example: TSpecExample; const Dialect: TMarkdownDialect; out FullParseHtml: string; out FailureDetail: string): Boolean;
    class function CreateSpecParser(const Dialect: TMarkdownDialect): IMarkdownIncrementalParser;
    class procedure AppendInChunks(const Parser: IMarkdownIncrementalParser; const Source: string; const Seed: Cardinal);
    class function DeleteSlice(const Parser: IMarkdownIncrementalParser; const State: TMutationState): TMutationState;
    class function InsertMarker(const Parser: IMarkdownIncrementalParser; const State: TMutationState): TMutationState;
    class function ReplaceSlice(const Parser: IMarkdownIncrementalParser; const State: TMutationState): TMutationState;
    class function TryVerifyMutation(const Parser: IMarkdownIncrementalParser; const Content: string; const Dialect: TMarkdownDialect; const MutationName: string; out FailureDetail: string): Boolean;
    class function ReplaceSliceInText(const Value: string; const StartIndex, Count: Integer; const Replacement: string): string;
    class function SeedForExample(const Number: Integer): Cardinal;
    class function NextSeed(const Seed: Cardinal): Cardinal;
    class function ValueFromSeed(const Seed: Cardinal; const Range: Integer): Integer;

  public
    [SetupFixture]
    procedure SetupFixture;

    [Test]
    [TestCase('Tabs', 'Tabs')]
    [TestCase('Backslash escapes', 'Backslash escapes')]
    [TestCase('Entity and numeric character references', 'Entity and numeric character references')]
    [TestCase('Precedence', 'Precedence')]
    [TestCase('Thematic breaks', 'Thematic breaks')]
    [TestCase('ATX headings', 'ATX headings')]
    [TestCase('Setext headings', 'Setext headings')]
    [TestCase('Indented code blocks', 'Indented code blocks')]
    [TestCase('Fenced code blocks', 'Fenced code blocks')]
    [TestCase('HTML blocks', 'HTML blocks')]
    [TestCase('Link reference definitions', 'Link reference definitions')]
    [TestCase('Paragraphs', 'Paragraphs')]
    [TestCase('Blank lines', 'Blank lines')]
    [TestCase('Block quotes', 'Block quotes')]
    [TestCase('List items', 'List items')]
    [TestCase('Lists', 'Lists')]
    [TestCase('Inlines', 'Inlines')]
    [TestCase('Code spans', 'Code spans')]
    [TestCase('Emphasis and strong emphasis', 'Emphasis and strong emphasis')]
    [TestCase('Links', 'Links')]
    [TestCase('Images', 'Images')]
    [TestCase('Autolinks', 'Autolinks')]
    [TestCase('Raw HTML', 'Raw HTML')]
    [TestCase('Hard line breaks', 'Hard line breaks')]
    [TestCase('Soft line breaks', 'Soft line breaks')]
    [TestCase('Textual content', 'Textual content')]
    procedure Append_CommonMarkSectionInChunks_MatchesFullParseHtml(const Section: string);

    [Test]
    [TestCase('Tables (extension)', 'Tables (extension)')]
    [TestCase('Task list items (extension)', 'Task list items (extension)')]
    [TestCase('Strikethrough (extension)', 'Strikethrough (extension)')]
    [TestCase('Autolinks (extension)', 'Autolinks (extension)')]
    [TestCase('Disallowed Raw HTML (extension)', 'Disallowed Raw HTML (extension)')]
    procedure Append_GfmSectionInChunks_MatchesFullParseHtml(const Section: string);

    [Test]
    [TestCase('Tabs', 'Tabs')]
    [TestCase('Backslash escapes', 'Backslash escapes')]
    [TestCase('Entity and numeric character references', 'Entity and numeric character references')]
    [TestCase('Precedence', 'Precedence')]
    [TestCase('Thematic breaks', 'Thematic breaks')]
    [TestCase('ATX headings', 'ATX headings')]
    [TestCase('Setext headings', 'Setext headings')]
    [TestCase('Indented code blocks', 'Indented code blocks')]
    [TestCase('Fenced code blocks', 'Fenced code blocks')]
    [TestCase('HTML blocks', 'HTML blocks')]
    [TestCase('Link reference definitions', 'Link reference definitions')]
    [TestCase('Paragraphs', 'Paragraphs')]
    [TestCase('Blank lines', 'Blank lines')]
    [TestCase('Block quotes', 'Block quotes')]
    [TestCase('List items', 'List items')]
    [TestCase('Lists', 'Lists')]
    [TestCase('Inlines', 'Inlines')]
    [TestCase('Code spans', 'Code spans')]
    [TestCase('Emphasis and strong emphasis', 'Emphasis and strong emphasis')]
    [TestCase('Links', 'Links')]
    [TestCase('Images', 'Images')]
    [TestCase('Autolinks', 'Autolinks')]
    [TestCase('Raw HTML', 'Raw HTML')]
    [TestCase('Hard line breaks', 'Hard line breaks')]
    [TestCase('Soft line breaks', 'Soft line breaks')]
    [TestCase('Textual content', 'Textual content')]
    procedure ReplaceRange_CommonMarkSectionMutations_MatchesFullParseHtml(const Section: string);

    [Test]
    [TestCase('Tables (extension)', 'Tables (extension)')]
    [TestCase('Task list items (extension)', 'Task list items (extension)')]
    [TestCase('Strikethrough (extension)', 'Strikethrough (extension)')]
    [TestCase('Autolinks (extension)', 'Autolinks (extension)')]
    [TestCase('Disallowed Raw HTML (extension)', 'Disallowed Raw HTML (extension)')]
    procedure ReplaceRange_GfmSectionMutations_MatchesFullParseHtml(const Section: string);

    [Test]
    procedure ReplaceRange_StartIndexOutOfBounds_RaisesMarkdownError;
  end;

  [TestFixture]
  TIncrementalFailureTests = class
  private
    const
      ParagraphCount = 600;
      EditPosition = 100;
      // The parse that looks for the boundary is the first, the first group of segments the second.
      SecondGroupParse = 3;
    var
      FFailure: IInterface;
      FPipeline: IMarkdownPipeline;
      FParser: IMarkdownIncrementalParser;
    class function Paragraphs(const Word: string): string;
    procedure FailOnParse(const Number: Integer);

  public
    [Setup]
    procedure Setup;

    [Test]
    procedure Append_ParseFailsBetweenSegments_KeepsEveryPartOnce;

    [Test]
    procedure ReplaceRange_ParseFailsBetweenSegments_KeepsTheTextFromBeforeTheEdit;

    [Test]
    procedure ReplaceRange_AfterAFailedEdit_AppliesTheSameEdit;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.Generics.Collections,
  Markdown4D,
  Markdown4D.Ast.Interfaces,
  Markdown4D.Pipeline,
  Markdown4D.Parser.Incremental;

type
  EParseFailure = class(Exception);

  // Fails one chosen parse, counted from the moment it is armed.
  TFailingParse = class(TInterfacedObject, IMarkdownExtension, IMarkdownDocumentProcessor)
  private
    var
      FParsesUntilFailure: Integer;
  public
    procedure Setup(const Pipeline: IMarkdownPipelineBuilder);
    procedure Process(const Document: IMarkdownDocument);
    procedure FailOnParse(const Number: Integer);
  end;

procedure TFailingParse.Setup(const Pipeline: IMarkdownPipelineBuilder);
begin
  Pipeline.RegisterDocumentProcessor(Self, TMarkdownPriorities.ExtensionProcessor);
end;

procedure TFailingParse.Process(const Document: IMarkdownDocument);
begin
  if FParsesUntilFailure = 0 then
    Exit;

  Dec(FParsesUntilFailure);
  if FParsesUntilFailure = 0 then
    raise EParseFailure.Create('Failure inside a parse');
end;

procedure TFailingParse.FailOnParse(const Number: Integer);
begin
  FParsesUntilFailure := Number;
end;

procedure TIncrementalFailureTests.Setup;
begin
  const Failure = TFailingParse.Create;
  FFailure := Failure;
  FPipeline := TMarkdownPipeline.Create.UseCommonMark.Use(Failure).Build;
  FParser := TMarkdownIncrementalParser.CreateParser(FPipeline);
end;

class function TIncrementalFailureTests.Paragraphs(const Word: string): string;
begin
  const Builder = TStringBuilder.Create;
  try
    for var Index := 1 to ParagraphCount do
    begin
      Builder.AppendFormat('%s %d of a document that is long enough for several segments.'#10#10, [Word, Index]);
    end;

    Result := Builder.ToString;
  finally
    Builder.Free;
  end;
end;

procedure TIncrementalFailureTests.FailOnParse(const Number: Integer);
begin
  (FFailure as TFailingParse).FailOnParse(Number);
end;

procedure TIncrementalFailureTests.Append_ParseFailsBetweenSegments_KeepsEveryPartOnce;
begin
  const Source = Paragraphs('first');
  FailOnParse(SecondGroupParse);

  Assert.WillRaise(
    procedure
    begin
      FParser.Append(Source);
    end,
    EParseFailure);
  FParser.Append('last');

  Assert.AreEqual(FPipeline.ToHtml(Source + 'last'), FParser.ToHtml);
end;

procedure TIncrementalFailureTests.ReplaceRange_ParseFailsBetweenSegments_KeepsTheTextFromBeforeTheEdit;
begin
  const Source = Paragraphs('first');
  const Inserted = Paragraphs('inserted');
  FParser.Append(Source);
  FailOnParse(SecondGroupParse);

  Assert.WillRaise(
    procedure
    begin
      FParser.ReplaceRange(EditPosition, 0, Inserted);
    end,
    EParseFailure);

  Assert.AreEqual(FPipeline.ToHtml(Source), FParser.ToHtml);
end;

procedure TIncrementalFailureTests.ReplaceRange_AfterAFailedEdit_AppliesTheSameEdit;
begin
  const Source = Paragraphs('first');
  const Inserted = Paragraphs('inserted');
  const Expected = Copy(Source, 1, EditPosition - 1) + Inserted + Copy(Source, EditPosition, MaxInt);
  FParser.Append(Source);
  FailOnParse(SecondGroupParse);
  Assert.WillRaise(
    procedure
    begin
      FParser.ReplaceRange(EditPosition, 0, Inserted);
    end,
    EParseFailure);

  FParser.ReplaceRange(EditPosition, 0, Inserted);

  Assert.AreEqual(FPipeline.ToHtml(Expected), FParser.ToHtml);
end;

procedure TIncrementalEquivalenceTests.SetupFixture;
begin
  FCommonMarkExamples := TSpecCorpus.LoadExamples(TSpecCorpus.CommonMarkCorpusFileName);
  FGfmExamples := TSpecCorpus.LoadExamples(TSpecCorpus.GfmCorpusFileName);
end;

procedure TIncrementalEquivalenceTests.Append_CommonMarkSectionInChunks_MatchesFullParseHtml(const Section: string);
begin
  AssertSection(FCommonMarkExamples, Section, TMarkdownDialect.CommonMark, TEquivalenceMode.Streaming);
end;

procedure TIncrementalEquivalenceTests.Append_GfmSectionInChunks_MatchesFullParseHtml(const Section: string);
begin
  AssertSection(FGfmExamples, Section, TMarkdownDialect.Gfm, TEquivalenceMode.Streaming);
end;

procedure TIncrementalEquivalenceTests.ReplaceRange_CommonMarkSectionMutations_MatchesFullParseHtml(const Section: string);
begin
  AssertSection(FCommonMarkExamples, Section, TMarkdownDialect.CommonMark, TEquivalenceMode.Mutations);
end;

procedure TIncrementalEquivalenceTests.ReplaceRange_GfmSectionMutations_MatchesFullParseHtml(const Section: string);
begin
  AssertSection(FGfmExamples, Section, TMarkdownDialect.Gfm, TEquivalenceMode.Mutations);
end;

class procedure TIncrementalEquivalenceTests.AssertSection(const Examples: TArray<TSpecExample>; const Section: string; const Dialect: TMarkdownDialect; const Mode: TEquivalenceMode);
begin
  const SectionExamples = TSpecCorpus.FilterBySection(Examples, Section);
  const SectionIsEmpty = (Length(SectionExamples) = 0);
  if SectionIsEmpty then
    Assert.Fail(Format(TSpecCorpus.EmptySectionMessageFormat, [Section]));

  const FailingNumbers = TList<Integer>.Create;
  try
    var FirstFailureDetail := '';

    for var Example in SectionExamples do
    begin
      var FailureDetail: string;
      const Passed = TryExample(Example, Dialect, Mode, FailureDetail);
      if not Passed then
      begin
        FailingNumbers.Add(Example.Number);

        const IsFirstFailure = (FailingNumbers.Count = 1);
        if IsFirstFailure then
          FirstFailureDetail := Format('example %d: %s', [Example.Number, FailureDetail]);
      end;
    end;

    const HasFailures = (FailingNumbers.Count > 0);
    if HasFailures then
      Assert.Fail(Format(TSpecCorpus.SectionFailuresMessageFormat,
        [FailingNumbers.Count, Length(SectionExamples), Section, TSpecCorpus.JoinNumbers(FailingNumbers.ToArray), FirstFailureDetail]));
  finally
    FailingNumbers.Free;
  end;
end;

class function TIncrementalEquivalenceTests.TryExample(const Example: TSpecExample; const Dialect: TMarkdownDialect; const Mode: TEquivalenceMode; out FailureDetail: string): Boolean;
begin
  case Mode of
    TEquivalenceMode.Streaming:
      Result := TryStreamingExample(Example, Dialect, FailureDetail);
    TEquivalenceMode.Mutations:
      Result := TryMutationExample(Example, Dialect, FailureDetail);
  else
    raise EArgumentOutOfRangeException.CreateFmt('Unsupported equivalence mode %d', [Ord(Mode)]);
  end;
end;

class function TIncrementalEquivalenceTests.TryStreamingExample(const Example: TSpecExample; const Dialect: TMarkdownDialect; out FailureDetail: string): Boolean;
begin
  FailureDetail := '';

  try
    var FullParseHtml: string;
    const FullParseMatchesSpec = CheckFullParseMatchesSpec(Example, Dialect, FullParseHtml, FailureDetail);
    if not FullParseMatchesSpec then
    begin
      Result := False;
      Exit;
    end;

    const Parser = CreateSpecParser(Dialect);
    AppendInChunks(Parser, Example.Markdown, SeedForExample(Example.Number));

    const StreamedHtml = TSpecCorpus.NormalizeLineEndings(Parser.ToHtml);
    Result := (StreamedHtml = FullParseHtml);
    if not Result then
      FailureDetail := Format('streamed HTML differs from full-parse HTML. Full-parse: <%s>, streamed: <%s>', [FullParseHtml, StreamedHtml]);
  except
    on E: Exception do
    begin
      FailureDetail := Format('%s: %s', [E.ClassName, E.Message]);
      Result := False;
    end;
  end;
end;

class function TIncrementalEquivalenceTests.TryMutationExample(const Example: TSpecExample; const Dialect: TMarkdownDialect; out FailureDetail: string): Boolean;
begin
  FailureDetail := '';

  try
    var FullParseHtml: string;
    const FullParseMatchesSpec = CheckFullParseMatchesSpec(Example, Dialect, FullParseHtml, FailureDetail);
    if not FullParseMatchesSpec then
    begin
      Result := False;
      Exit;
    end;

    const Parser = CreateSpecParser(Dialect);
    Parser.Append(Example.Markdown);

    var State: TMutationState;
    State.Content := Example.Markdown;
    State.Seed := SeedForExample(Example.Number);

    State := DeleteSlice(Parser, State);
    if not TryVerifyMutation(Parser, State.Content, Dialect, 'delete', FailureDetail) then
    begin
      Result := False;
      Exit;
    end;

    State := InsertMarker(Parser, State);
    if not TryVerifyMutation(Parser, State.Content, Dialect, 'insert', FailureDetail) then
    begin
      Result := False;
      Exit;
    end;

    State := ReplaceSlice(Parser, State);
    if not TryVerifyMutation(Parser, State.Content, Dialect, 'replace', FailureDetail) then
    begin
      Result := False;
      Exit;
    end;

    Result := True;
  except
    on E: Exception do
    begin
      FailureDetail := Format('%s: %s', [E.ClassName, E.Message]);
      Result := False;
    end;
  end;
end;

class function TIncrementalEquivalenceTests.CheckFullParseMatchesSpec(const Example: TSpecExample; const Dialect: TMarkdownDialect; out FullParseHtml: string; out FailureDetail: string): Boolean;
begin
  FailureDetail := '';
  FullParseHtml := TSpecCorpus.NormalizeLineEndings(TMarkdown.ToUnsafeHtml(Example.Markdown, Dialect));

  const SpecHtml = TSpecCorpus.NormalizeLineEndings(Example.ExpectedHtml);
  Result := (FullParseHtml = SpecHtml);
  if not Result then
    FailureDetail := Format('full-parse HTML differs from the spec expected HTML. Expected: <%s>, full-parse: <%s>', [SpecHtml, FullParseHtml]);
end;

// The conformance corpus expects the specification output, so the streamed
// parser has to run the same unsafe pipeline the full parse is compared against.
class function TIncrementalEquivalenceTests.CreateSpecParser(const Dialect: TMarkdownDialect): IMarkdownIncrementalParser;
begin
  var Builder := TMarkdownPipeline.Create.UseCommonMark;

  const IsGfmDialect = (Dialect = TMarkdownDialect.Gfm);
  if IsGfmDialect then
    Builder := Builder.UseGfm;

  Result := TMarkdownIncrementalParser.CreateParser(Builder.UnsafeHtml.UnsafeLinks.Build);
end;

class procedure TIncrementalEquivalenceTests.AppendInChunks(const Parser: IMarkdownIncrementalParser; const Source: string; const Seed: Cardinal);
begin
  var CurrentSeed := Seed;
  var Position := 1;

  while Position <= Length(Source) do
  begin
    CurrentSeed := NextSeed(CurrentSeed);
    const Remaining = Length(Source) - Position + 1;
    const ChunkLength = Min(1 + ValueFromSeed(CurrentSeed, MaxChunkLength), Remaining);
    Parser.Append(Copy(Source, Position, ChunkLength));
    Inc(Position, ChunkLength);
  end;
end;

class function TIncrementalEquivalenceTests.DeleteSlice(const Parser: IMarkdownIncrementalParser; const State: TMutationState): TMutationState;
begin
  const ContentLength = Length(State.Content);
  if ContentLength = 0 then
  begin
    Result := State;
    Exit;
  end;

  const StartSeed = NextSeed(State.Seed);
  const StartIndex = 1 + ValueFromSeed(StartSeed, ContentLength);
  const CountSeed = NextSeed(StartSeed);
  const Count = 1 + ValueFromSeed(CountSeed, ContentLength - StartIndex + 1);
  Parser.ReplaceRange(StartIndex, Count, '');

  Result.Content := ReplaceSliceInText(State.Content, StartIndex, Count, '');
  Result.Seed := CountSeed;
end;

class function TIncrementalEquivalenceTests.InsertMarker(const Parser: IMarkdownIncrementalParser; const State: TMutationState): TMutationState;
begin
  const StartSeed = NextSeed(State.Seed);
  const StartIndex = 1 + ValueFromSeed(StartSeed, Length(State.Content) + 1);
  Parser.ReplaceRange(StartIndex, 0, InsertedMarker);

  Result.Content := ReplaceSliceInText(State.Content, StartIndex, 0, InsertedMarker);
  Result.Seed := StartSeed;
end;

class function TIncrementalEquivalenceTests.ReplaceSlice(const Parser: IMarkdownIncrementalParser; const State: TMutationState): TMutationState;
begin
  const ContentLength = Length(State.Content);
  if ContentLength = 0 then
  begin
    Result := State;
    Exit;
  end;

  const StartSeed = NextSeed(State.Seed);
  const StartIndex = 1 + ValueFromSeed(StartSeed, ContentLength);
  const CountSeed = NextSeed(StartSeed);
  const Count = 1 + ValueFromSeed(CountSeed, ContentLength - StartIndex + 1);
  Parser.ReplaceRange(StartIndex, Count, ReplacementMarker);

  Result.Content := ReplaceSliceInText(State.Content, StartIndex, Count, ReplacementMarker);
  Result.Seed := CountSeed;
end;

class function TIncrementalEquivalenceTests.TryVerifyMutation(const Parser: IMarkdownIncrementalParser; const Content: string; const Dialect: TMarkdownDialect; const MutationName: string; out FailureDetail: string): Boolean;
begin
  FailureDetail := '';

  const ExpectedHtml = TSpecCorpus.NormalizeLineEndings(TMarkdown.ToUnsafeHtml(Content, Dialect));
  const IncrementalHtml = TSpecCorpus.NormalizeLineEndings(Parser.ToHtml);
  Result := (IncrementalHtml = ExpectedHtml);
  if not Result then
    FailureDetail := Format('after %s mutation the incremental HTML differs from the full-parse HTML. Mutated markdown: <%s>, full-parse: <%s>, incremental: <%s>',
      [MutationName, Content, ExpectedHtml, IncrementalHtml]);
end;

class function TIncrementalEquivalenceTests.ReplaceSliceInText(const Value: string; const StartIndex, Count: Integer; const Replacement: string): string;
begin
  const Prefix = Copy(Value, 1, StartIndex - 1);
  const Suffix = Copy(Value, StartIndex + Count, MaxInt);
  Result := Format('%s%s%s', [Prefix, Replacement, Suffix]);
end;

class function TIncrementalEquivalenceTests.SeedForExample(const Number: Integer): Cardinal;
begin
  Result := NextSeed(NextSeed(Cardinal(Number)));
end;

class function TIncrementalEquivalenceTests.NextSeed(const Seed: Cardinal): Cardinal;
begin
  Result := Cardinal((Seed * LcgMultiplier + LcgIncrement) and LcgMask);
end;

class function TIncrementalEquivalenceTests.ValueFromSeed(const Seed: Cardinal; const Range: Integer): Integer;
begin
  const Mixed = Seed xor (Seed shr 16);
  Result := Integer(Mixed mod Cardinal(Range));
end;

procedure TIncrementalEquivalenceTests.ReplaceRange_StartIndexOutOfBounds_RaisesMarkdownError;
begin
  const Parser = CreateSpecParser(TMarkdownDialect.CommonMark);
  Parser.Append('hello');

  Assert.WillRaise(
    procedure
    begin
      Parser.ReplaceRange(100, 1, 'x');
    end,
    EMarkdownError,
    'ReplaceRange must raise EMarkdownError when the start index is out of bounds');
end;

end.
