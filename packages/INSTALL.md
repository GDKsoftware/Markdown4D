# Markdown4D package build and IDE installation

This folder contains the runtime and design-time packages that make the
Markdown4D VCL and FMX components available on the RAD Studio component palette.

## Packages

| Package | Kind | Requires | Contains |
|---------|------|----------|----------|
| `Markdown4D.Core` | runtime | `rtl` | all `Source\Core` + `Source\Layout` units (framework-neutral) |
| `Markdown4D.Vcl` | runtime | `rtl`, `vcl`, `vclimg`, `Markdown4D.Core` | `Source\Vcl` painter/viewer/editor, plus the formula font loader `Markdown4D.Vcl.MathFont` |
| `Markdown4D.Fmx` | runtime | `rtl`, `fmx`, `Markdown4D.Core` | `Source\Fmx` painter/viewer/editor, plus the formula font loader `Markdown4D.Fmx.MathFont` |
| `Markdown4D.Vcl.Design` | design-time | `designide`, `Markdown4D.Vcl` | `Markdown4D.Vcl.Register` (+ palette icons) |
| `Markdown4D.Fmx.Design` | design-time | `designide`, `Markdown4D.Fmx` | `Markdown4D.Fmx.Register` (+ palette icons) |

Both design packages register `TMarkdownViewer` and `TMarkdownEditor` on a
component palette page named **Markdown4D**.

## Formula font

The two framework packages carry `Source\Fonts\STIXTwoMath-Regular.otf` as a
resource (`Source\Fonts\STIXTwoMath.rc`, compiled to `STIXTwoMath.res`, about
840 KB). Nothing installs it by itself: an application that wants the bundled
font for its formulas adds `Markdown4D.Vcl.MathFont` or `Markdown4D.Fmx.MathFont`
to a uses clause, which registers the font for that process only. The
registration runs when the first viewer or editor is created. Without the
unit, formulas use the math font the platform ships with: Cambria Math on
Windows, STIX Two Math on macOS 13 and later.

What the FMX loader can do depends on the platform's font manager:

| Platform | Without Skia | With Skia (`GlobalUseSkia := True`) |
|---|---|---|
| Windows | installs (GDI+ and DirectWrite) | installs |
| macOS | installs (CoreText) | installs |
| iOS, Android, Linux | no font manager service; formulas fall back | installs through the Skia font manager |

The fallback family exists only on Windows and macOS; on the other platforms
the OS substitutes its default font, which carries the Unicode math symbols
but not the metrics the formula layout is tuned for.

On Windows the FMX font manager finishes a registration with a synchronous
`WM_FONTCHANGE` broadcast to every top-level window, so an unresponsive
application elsewhere on the desktop stalls the FMX loader until that
application responds again. The VCL loader registers through
`AddFontMemResourceEx`, which does not broadcast.

## Build outputs

- BPL (Win32) → `$(BDSCOMMONDIR)\Bpl` (e.g. `C:\Users\Public\Documents\Embarcadero\Studio\37.0\Bpl`), the standard shared package folder, which is always on the IDE's package search path, so design-time packages and their runtime dependencies load without any PATH configuration
- BPL (Win64, Win64x) → `$(BDSCOMMONDIR)\Bpl\Win64` and `$(BDSCOMMONDIR)\Bpl\Win64x`, kept out of the Win32 folder because the BPL file names are identical across platforms
- DCP (Win32) → `$(BDSCOMMONDIR)\Dcp`, and for Win64 and Win64x → `$(BDSCOMMONDIR)\Dcp\Win64` and `$(BDSCOMMONDIR)\Dcp\Win64x`, the IDE's default DCP folders, which are on the default library path, so projects and other packages that require Markdown4D find the `.dcp`s without any library path changes
- DCU → `packages\<Platform>\<Config>`

`{$LIBSUFFIX AUTO}` appends the compiler's product version to the runtime BPL
name automatically, so the same sources produce `Markdown4D.Core290.bpl` on
Delphi 12 Athens and `Markdown4D.Core370.bpl` on Delphi 13. No manual edits are
needed to target either version.

## How to build (command line)

From a Developer Command Prompt (or after calling `rsvars.bat`), build in
dependency order:

```
msbuild packages\Markdown4D.Core.dproj        /t:Build /p:Config=Release /p:Platform=Win32
msbuild packages\Markdown4D.Vcl.dproj         /t:Build /p:Config=Release /p:Platform=Win32
msbuild packages\Markdown4D.Fmx.dproj         /t:Build /p:Config=Release /p:Platform=Win32
msbuild packages\Markdown4D.Vcl.Design.dproj  /t:Build /p:Config=Release /p:Platform=Win32
msbuild packages\Markdown4D.Fmx.Design.dproj  /t:Build /p:Config=Release /p:Platform=Win32
```

The runtime packages `Core`, `Vcl` and `Fmx` also target **Win64** and
**Win64x**; build them the same way with `/p:Platform=Win64` or
`/p:Platform=Win64x`. The IDE greys out a component on the palette when its
runtime package does not list the project's target platform. `Vcl.Design` and
`Fmx.Design` also target Win64x, for the 64-bit IDE; build them the same way
with `/p:Platform=Win64x`.

`build.bat` in the repository root also builds all five packages (Release,
Win32), the three runtime packages for Win64 and Win64x, and both design
packages (`Vcl.Design` and `Fmx.Design`) for Win64x as part of the standard
build.

## Palette icons

`packages\icons\make-icons.ps1` renders the 24x24 and 32x32 palette glyphs
(`TMARKDOWNVIEWER.bmp` / `TMARKDOWNEDITOR.bmp`, a rounded "M" + down-arrow on
brand blue). `Markdown4D.Icons.rc` is compiled with `brcc32` into
`Markdown4D.Vcl.Icons.dcr` and `Markdown4D.Fmx.Icons.dcr`, which the design
packages embed via `{$R}`. The 24px bitmap is the palette glyph the IDE scales
for high DPI; the 32px bitmap is included as a higher-resolution spare. To
regenerate:

```
powershell -ExecutionPolicy Bypass -File packages\icons\make-icons.ps1
brcc32 packages\Markdown4D.Icons.rc -fopackages\Markdown4D.Vcl.Icons.dcr
brcc32 packages\Markdown4D.Icons.rc -fopackages\Markdown4D.Fmx.Icons.dcr
```

## Manual IDE installation (per developer machine)

Installation registers the BPLs with the IDE; it is a one-time manual step and
is **not** performed by the automated build.

1. Build the packages (Release, Win32) as above, or run `build.bat`.
2. In RAD Studio open `packages\Markdown4D.Core.dproj`, then the `Vcl` and `Fmx`
   runtime packages, and **Compile** each (Project ▸ Build). Runtime packages
   are not installed, only compiled.
3. Open `packages\Markdown4D.Vcl.Design.dproj`, right-click the project in the
   Project Manager and choose **Install**. Repeat for
   `packages\Markdown4D.Fmx.Design.dproj`. The IDE reports that
   `TMarkdownViewer` and `TMarkdownEditor` were registered.
4. Applications linked without runtime packages (the default) need nothing
   extra. Only when an application is built WITH runtime packages and runs
   outside the IDE do the runtime BPLs need to be findable: copy them next to
   the executable or add the shared Bpl folder to the system `PATH`.
5. Drop `TMarkdownViewer` / `TMarkdownEditor` from the **Markdown4D** palette
   page onto a form. The control renders a live sample document at design time.

To uninstall: Component ▸ Install Packages ▸ select each Markdown4D design
package ▸ Remove.

### Installing in the 64-bit IDE

Delphi 13 also ships a 64-bit IDE, which loads design-time packages built for
**Win64x**, not Win32. The Win32 steps above are for the 32-bit IDE; the 64-bit
IDE needs its own build and install:

1. Build the three runtime packages and both design packages for Win64x
   (Release), either with `build.bat` or by hand:

   ```
   msbuild packages\Markdown4D.Core.dproj        /t:Build /p:Config=Release /p:Platform=Win64x
   msbuild packages\Markdown4D.Vcl.dproj         /t:Build /p:Config=Release /p:Platform=Win64x
   msbuild packages\Markdown4D.Fmx.dproj         /t:Build /p:Config=Release /p:Platform=Win64x
   msbuild packages\Markdown4D.Vcl.Design.dproj  /t:Build /p:Config=Release /p:Platform=Win64x
   msbuild packages\Markdown4D.Fmx.Design.dproj  /t:Build /p:Config=Release /p:Platform=Win64x
   ```

   The BPLs go to `$(BDSCOMMONDIR)\Bpl\Win64x`, a separate folder from the Win32
   ones, so installing for one IDE never overwrites the other's files.
2. The 64-bit IDE does not search that folder for the runtime BPLs the design
   packages depend on. Add it to the user `PATH`, for example
   `C:\Users\Public\Documents\Embarcadero\Studio\37.0\Bpl\Win64x`, and restart the
   IDE so it sees the change.
3. In the 64-bit IDE open `packages\Markdown4D.Vcl.Design.dproj`. In the Project
   Manager make **Windows 64-bit (Modern)** the active target platform and
   **Release** the active configuration, then right-click the project and choose
   **Install**. Repeat for `packages\Markdown4D.Fmx.Design.dproj`. With the IDE
   defaults (Debug, or Windows 64-bit) the build stops with E2225 on
   `designide` or E2202 on the runtime package.

The two IDEs keep separate package lists, so install in each IDE you use.

## C++Builder

The runtime packages `Core`, `Vcl` and `Fmx` have **C/C++ Output file
generation** set to *Generate all C++Builder files*
(`DCC_CBuilderOutput=All`). Every build of them therefore also writes what a
C++Builder project needs:

- headers (`.hpp`), one per unit → `$(BDSCOMMONDIR)\hpp\<Platform>`
- import libraries (`.bpi`) and static libraries (`.lib`, on Win64 `.a`) →
  next to the `.dcp`s, in `$(BDSCOMMONDIR)\Dcp` for Win32 and in
  `$(BDSCOMMONDIR)\Dcp\Win64` and `$(BDSCOMMONDIR)\Dcp\Win64x`

The Delphi compiler writes these files itself, also on an installation without
C++Builder, where they are simply not used.

For Win64x both folders are on C++Builder's default include and library
paths, so a C++ project finds the headers and libraries without path changes.

To use the viewer from a C++ project:

1. Build the three runtime packages for the platform of the C++ project, as
   in [How to build](#how-to-build-command-line). For the Windows 64-bit
   (Modern) toolchain that is `/p:Platform=Win64x`.
2. Install the design packages as described above and put a `TMarkdownViewer`
   from the component palette on the form. The IDE adds the include of
   `Markdown4D.Vcl.Viewer.hpp` (or `Markdown4D.Fmx.Viewer.hpp`) and
   `#pragma link "Markdown4D.Vcl.Viewer"` (or `"Markdown4D.Fmx.Viewer"`) to
   the unit of the form. When you create the control in code, add those two
   lines yourself.
3. Build the project. The header of the control names the libraries to link,
   so the project needs no library settings: the `.bpi` import libraries when
   it links with runtime packages, the static `.lib` libraries otherwise. With
   runtime packages the Markdown4D BPLs must be findable when the application
   runs.

In a C++ project the IDE lists a component only when the runtime package that
holds it was built with C++ output for the platform of the IDE itself, which
is Win32 for the 32-bit IDE. That is why the option is set for every platform
and not for Win64x alone.

`Examples\ViewerCppBuilderVCL` and `Examples\ViewerCppBuilderFMX` are minimal
projects that do exactly this: a form with a `TMarkdownViewer` in its `.dfm` or
`.fmx`, linked statically. `build.bat` builds both with the Win64x toolchain
(`bcc64x`) when C++Builder is installed. Win32 and Win64 get the same files
from the package build, but no C++ project in this repository is built for
them.

### Namespaces in the generated headers

A unit `Markdown4D.Vcl.Viewer` becomes the C++ namespace
`Markdown4d::Vcl::Viewer`, and a generated header normally ends by opening
every level of it with `using namespace`. Two things go wrong with the unit
names of this library, and the sources carry `$HPPEMIT` directives for both.
A Delphi build ignores them.

**Names that exist twice.** With `using namespace Markdown4d;` in effect, the
names `Vcl` and `Fmx` mean two namespaces at once, and any VCL or FMX header
included after a Markdown4D header stops on *reference to 'Vcl' is
ambiguous*. Every unit therefore switches that directive off:

```pascal
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}
```

The same is done one level down where a unit name ends in the name of an RTL
namespace (`Markdown4D.Highlighter.Xml`, `Markdown4D.Image.Svg.Xml`), and for
`Markdown4D.Layout.DisplayList`, whose `IDisplayItem` is also the name of a
Windows shell interface. Each header still opens the namespace of its own
unit, so `TMarkdownViewer`, `TMarkdownThemePreset` and the facade `TMarkdown`
are used without qualification.

**Lookups from inside.** Inside `Markdown4d::Vcl::Viewer` the name
`Vcl::Controls` is looked up in `Markdown4d::Vcl` first, which hides the VCL's
own `Vcl` namespace. Each unit under `Source\Vcl` and `Source\Fmx` that names
a VCL or FMX type in its interface therefore emits a namespace alias:

```pascal
(*$HPPEMIT 'namespace Markdown4d { namespace Vcl { namespace Controls = ::Vcl::Controls; } }'*)
```

A new unit needs the first directive, and a unit that starts using a type
from another VCL or FMX unit in its interface needs the matching alias. The
C++Builder examples in `build.bat` fail when an alias is missing in a header
the viewer pulls in.

### Libraries named in the headers

For a package without dots in its name the IDE adds the package libraries to a
C++ project as soon as a component lands on a form. It cuts a package name at
its first dot, so for `Markdown4D.Vcl` it looks for a package `Markdown4D`
and adds nothing. The units of the four controls therefore emit the libraries
into their own header:

```pascal
{$HPPEMIT '#ifdef USEPACKAGES'}
{$HPPEMIT '  #pragma link "Markdown4D.Core.bpi"'}
{$HPPEMIT '  #pragma link "Markdown4D.Vcl.bpi"'}
{$HPPEMIT '#else'}
{$HPPEMIT '  #pragma link "Markdown4D.Core.lib"'}
{$HPPEMIT '  #pragma link "Markdown4D.Vcl.lib"'}
{$HPPEMIT '#endif'}
```

The VCL controls name `vclimg` in the same way, which a new C++ project does
not link statically. A unit that adds a control needs the same block.

### Windows SDK headers

C++Builder 13 compiles against the Microsoft Windows SDK headers. RAD Studio
does not carry them itself: its installer patches an installed Windows SDK and
copies the result to `$(BDS)\include\windows\sdk`. When that step did not run,
every C++ build stops on `'windows.h' file not found`. To repair it:

1. Install the Windows SDK 10.0.26100, in a build that
   `$(BDS)\bin\windows\patchsdk\sdk.versions` lists.
2. Open a command prompt **as administrator**, go to
   `$(BDS)\bin\windows\patchsdk` and run `installsdk.exe -r -v 37` (37 for
   Delphi 13). Without administrator rights the tool cannot write to the
   installation folder and keeps retrying the copy.

## Published-property design decisions (Object Inspector / DFM streaming)

- **Theme → `ThemePreset` enum.** The full `TMarkdownTheme` is a rich object
  graph that the Object Inspector cannot edit without a custom property editor.
  A published `ThemePreset: (Light, Dark)` enum streams cleanly, is editable as
  a dropdown, and carries `default TMarkdownThemePreset.Light` (ordinal 0, which
  matches the zero-initialized field, so the default is omitted from the DFM).
  Code that needs full control still assigns the `Theme` object at run time (that
  property stays public, non-published).
- **`Text` → plain `string`.** The viewer/editor already hold the document as a
  single string in their model; a plain published `string` streams the whole
  document as one DFM value and needs no `TStrings`/`DefineProperties` plumbing.
  It is guarded by `stored IsTextStored`, which returns `False` while the
  design-time sample is showing so the placeholder sample is never written to the
  DFM.
- **`Images` → published TPersistent with a setter.** `Images` is a
  `TMarkdownViewerImageSettings` (holds `BaseUrl`). A read-only class property is
  only streamed by the RTL when it is a `csSubComponent` `TComponent`; a
  read-only `TPersistent` is skipped. The property therefore has a
  `write SetImages` setter that calls `Assign`, and the settings class overrides
  `Assign`, so `Images.BaseUrl` round-trips through DFM/FMX streaming.
- **Events.** `OnLinkClick`, `OnLinkHover`, `OnResolveImage`, `OnScroll`
  (viewer) and `OnChange`, `OnScroll` (editor) are published so the designer can
  wire handlers and stream them by method name.

DFM/FMX round-trip of these properties is covered by
`Tests\Markdown4D.Vcl.Design.Tests.pas` and `Tests\Markdown4D.Fmx.Design.Tests.pas`
(`WriteComponent`/`ReadComponent`), alongside the design-time-preview render
tests that exercise the `csDesigning` sample path.
