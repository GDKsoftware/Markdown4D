unit Markdown4D.Layout.KeyConvention;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

interface

uses
  System.Classes;

type
  // Which keys the controls answer to. MacOS follows Apple's text conventions:
  // Cmd where Windows has Ctrl, Option with an arrow or Delete for a word, and Cmd
  // with an arrow or Delete for the line or the document.
  TMarkdownKeyConvention = (Windows, MacOS);

  TMarkdownKeyConventionHelper = record helper for TMarkdownKeyConvention
    // The convention of the platform the program runs on. FMX does not turn
    // Ctrl into Cmd by itself, so a control asks this instead.
    class function Native: TMarkdownKeyConvention; static;
    // Ctrl or Cmd, on every platform, as FMX's own TMemo and TEdit check it.
    class function IsCommandHeld(const Shift: TShiftState): Boolean; static;
    // Key with the modifier a menu shows for it: Cmd on macOS, Ctrl elsewhere.
    function CommandShortCut(const Key: Word): TShortCut;
  end;

const
  UnhandledKeyConventionMessage = 'Unhandled key convention: %d';

implementation

uses
  System.SysUtils,
  Markdown4D.Defines;

class function TMarkdownKeyConventionHelper.Native: TMarkdownKeyConvention;
begin
  const IsApplePlatform = (TOSVersion.Platform in [TOSVersion.TPlatform.pfMacOS, TOSVersion.TPlatform.pfiOS]);
  if IsApplePlatform then
    Result := TMarkdownKeyConvention.MacOS
  else
    Result := TMarkdownKeyConvention.Windows;
end;

class function TMarkdownKeyConventionHelper.IsCommandHeld(const Shift: TShiftState): Boolean;
begin
  Result := Shift * [ssCtrl, ssCommand] <> [];
end;

function TMarkdownKeyConventionHelper.CommandShortCut(const Key: Word): TShortCut;
begin
  case Self of
    TMarkdownKeyConvention.Windows : Result := scCtrl or Key;
    TMarkdownKeyConvention.MacOS   : Result := scCommand or Key;
  else
    raise EMarkdownError.CreateFmt(UnhandledKeyConventionMessage, [Ord(Self)]);
  end;
end;

end.
