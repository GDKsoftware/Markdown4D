@echo off
setlocal

set ROOT=%~dp0
if not defined DELPHI_CE if exist "%ROOT%DELPHI.CE" set DELPHI_CE=1
rem The install root carries brackets, so every expansion of it stays quoted.
if not defined STUDIO_ROOT set "STUDIO_ROOT=C:\Program Files (x86)\Embarcadero\Studio"

rem Newest supported Delphi first: 37.0 is Delphi 13, 23.0 is Delphi 12 Athens.
rem Set MARKDOWN4D_STUDIO to a version number to force one of them.
if defined MARKDOWN4D_STUDIO (
    set "STUDIO_BIN=%STUDIO_ROOT%\%MARKDOWN4D_STUDIO%\bin"
) else (
    for %%V in (37.0 23.0) do (
        if not defined STUDIO_BIN if exist "%STUDIO_ROOT%\%%V\bin\bds.exe" set "STUDIO_BIN=%STUDIO_ROOT%\%%V\bin"
    )
)

set TEST_PROJECT=%ROOT%Tests\Markdown4D.Tests.dproj
set TEST_EXE=%ROOT%Tests\Win32\Debug\Markdown4D.Tests.exe
set FMX_TEST_PROJECT=%ROOT%Tests\Markdown4D.Fmx.Tests.dproj
set FMX_TEST_EXE=%ROOT%Tests\Win32\Debug\Markdown4D.Fmx.Tests.exe
set TEST_EXE_X64=%ROOT%Tests\Win64x\Debug\Markdown4D.Tests.exe
set FMX_TEST_EXE_X64=%ROOT%Tests\Win64x\Debug\Markdown4D.Fmx.Tests.exe
set RESULTS_DIR=%ROOT%Tests\results
set RESULTS_XML=%RESULTS_DIR%\dunitx-results.xml
set FMX_RESULTS_XML=%RESULTS_DIR%\dunitx-fmx-results.xml
set RESULTS_XML_X64=%RESULTS_DIR%\dunitx-results-win64x.xml
set FMX_RESULTS_XML_X64=%RESULTS_DIR%\dunitx-fmx-results-win64x.xml

if not defined STUDIO_BIN (
    echo [build] No supported Delphi found under "%STUDIO_ROOT%".
    echo [build] Looked for 37.0 ^(Delphi 13^) and 23.0 ^(Delphi 12 Athens^).
    echo [build] Set MARKDOWN4D_STUDIO to a version number, or STUDIO_ROOT to another install root.
    exit /b 1
)

if defined DELPHI_CE goto build_with_bds

set "RSVARS=%STUDIO_BIN%\rsvars.bat"
if not exist "%RSVARS%" (
    echo [build] rsvars.bat not found at "%RSVARS%".
    exit /b 1
)

echo [build] Using "%RSVARS%"

call "%RSVARS%"

echo.
echo === Building test suites ^(Debug, Win32 and Win64x^) ===
for %%A in (Win32 Win64x) do (
    for %%T in ("%TEST_PROJECT%" "%FMX_TEST_PROJECT%") do (
        msbuild "%%~T" /t:Build /p:Config=Debug /p:Platform=%%A /v:m
        if errorlevel 1 (
            echo.
            echo === TEST BUILD FAILED ^(%%A^): %%~nxT ===
            exit /b 1
        )
    )
)
goto run_tests

rem The Community Edition has no command-line compiler, so the IDE builds the
rem project group instead, with the platforms and configurations set in it. A
rem failed build keeps the IDE open and ends its log with a line "Failed".
:build_with_bds
if not exist "%STUDIO_BIN%\bds.exe" (
    echo [build] bds.exe not found at "%STUDIO_BIN%".
    exit /b 1
)

echo.
echo === Building Markdown4D.groupproj with bds -b ===
if exist "%ROOT%Markdown4D.err" del "%ROOT%Markdown4D.err"
"%STUDIO_BIN%\bds.exe" -ns -b "%ROOT%Markdown4D.groupproj"
findstr /b /c:"Failed" "%ROOT%Markdown4D.err" >nul
if not errorlevel 1 (
    echo.
    echo === BUILD FAILED: see Markdown4D.err ===
    exit /b 1
)

:run_tests
if not exist "%RESULTS_DIR%" mkdir "%RESULTS_DIR%"

echo.
echo === Running main test suite ^(Win32^) ===
"%TEST_EXE%" -xml:"%RESULTS_XML%" -exit:continue
set MAIN_EXIT=%ERRORLEVEL%

echo.
echo === Running FMX test suite ^(Win32^) ===
"%FMX_TEST_EXE%" -xml:"%FMX_RESULTS_XML%" -exit:continue
set FMX_EXIT=%ERRORLEVEL%

if defined DELPHI_CE goto report_results

echo.
echo === Running main test suite ^(Win64x^) ===
"%TEST_EXE_X64%" -xml:"%RESULTS_XML_X64%" -exit:continue
set MAIN_EXIT_X64=%ERRORLEVEL%

echo.
echo === Running FMX test suite ^(Win64x^) ===
"%FMX_TEST_EXE_X64%" -xml:"%FMX_RESULTS_XML_X64%" -exit:continue
set FMX_EXIT_X64=%ERRORLEVEL%

rem A failed suite does not stop the script: the rest of the sweep still runs, so
rem one run shows every error, and the script then ends with exit code 1.
:report_results
set TESTS_FAILED=
echo.
if "%MAIN_EXIT%"=="0" (
    echo === Main suite ^(Win32^): all tests passed ===
) else (
    echo === Main suite ^(Win32^): failures reported, exit code %MAIN_EXIT% ===
    set TESTS_FAILED=1
)
if "%FMX_EXIT%"=="0" (
    echo === FMX suite ^(Win32^): all tests passed ===
) else (
    echo === FMX suite ^(Win32^): failures reported, exit code %FMX_EXIT% ===
    set TESTS_FAILED=1
)
if defined DELPHI_CE goto update_dashboard

if "%MAIN_EXIT_X64%"=="0" (
    echo === Main suite ^(Win64x^): all tests passed ===
) else (
    echo === Main suite ^(Win64x^): failures reported, exit code %MAIN_EXIT_X64% ===
    set TESTS_FAILED=1
)
if "%FMX_EXIT_X64%"=="0" (
    echo === FMX suite ^(Win64x^): all tests passed ===
) else (
    echo === FMX suite ^(Win64x^): failures reported, exit code %FMX_EXIT_X64% ===
    set TESTS_FAILED=1
)

echo.
echo === Building example projects ^(Debug, Win32^) ===
for %%P in (
    "%ROOT%Examples\Markdown4DStudioVCL\Markdown4DStudioVCL.dproj"
    "%ROOT%Examples\StreamingMarkdownVCL\StreamingMarkdownVCL.dproj"
    "%ROOT%Examples\Markdown4DStudioFMX\Markdown4DStudioFMX.dproj"
    "%ROOT%Examples\StreamingMarkdownFMX\StreamingMarkdownFMX.dproj"
) do (
    msbuild "%%~P" /t:Build /p:Config=Debug /p:Platform=Win32 /v:m
    if errorlevel 1 (
        echo.
        echo === EXAMPLE BUILD FAILED: %%~nxP ===
        exit /b 1
    )
)

echo.
echo === Building Markdown4D packages ^(Release, Win32^) ===
for %%K in (
    "%ROOT%packages\Markdown4D.Core.dproj"
    "%ROOT%packages\Markdown4D.Vcl.dproj"
    "%ROOT%packages\Markdown4D.Fmx.dproj"
    "%ROOT%packages\Markdown4D.Vcl.Design.dproj"
    "%ROOT%packages\Markdown4D.Fmx.Design.dproj"
) do (
    msbuild "%%~K" /t:Build /p:Config=Release /p:Platform=Win32 /v:m
    if errorlevel 1 (
        echo.
        echo === PACKAGE BUILD FAILED: %%~nxK ===
        exit /b 1
    )
)

echo.
echo === Building runtime packages ^(Release, Win64 and Win64x^) ===
for %%A in (Win64 Win64x) do (
    for %%K in (
        "%ROOT%packages\Markdown4D.Core.dproj"
        "%ROOT%packages\Markdown4D.Vcl.dproj"
        "%ROOT%packages\Markdown4D.Fmx.dproj"
    ) do (
        msbuild "%%~K" /t:Build /p:Config=Release /p:Platform=%%A /v:m
        if errorlevel 1 (
            echo.
            echo === PACKAGE BUILD FAILED ^(%%A^): %%~nxK ===
            exit /b 1
        )
    )
)

echo.
echo === Building design packages ^(Release, Win64x^) ===
for %%K in (
    "%ROOT%packages\Markdown4D.Vcl.Design.dproj"
    "%ROOT%packages\Markdown4D.Fmx.Design.dproj"
) do (
    msbuild "%%~K" /t:Build /p:Config=Release /p:Platform=Win64x /v:m
    if errorlevel 1 (
        echo.
        echo === PACKAGE BUILD FAILED ^(Win64x^): %%~nxK ===
        exit /b 1
    )
)

rem The C++Builder examples compile against the headers and libraries that the
rem Win64x runtime packages above just wrote, so they prove those still work
rem from C++. A Delphi-only installation skips them. It can have bcc64x.exe
rem without the C++ headers, so the check looks for vcl.h as well.
echo.
echo === Building C++Builder examples ^(Release, Win64x^) ===
if not exist "%STUDIO_BIN%64\bcc64x.exe" (
    echo [build] bcc64x.exe not found: C++Builder is not installed, C++Builder examples skipped.
    goto update_dashboard
)
if not exist "%STUDIO_BIN%\..\include\windows\vcl\vcl.h" (
    echo [build] vcl.h not found: C++Builder is not installed, C++Builder examples skipped.
    goto update_dashboard
)
rem Started as Delphi only, the IDE writes EnvOptions.proj without the C++
rem paths, and msbuild then finds no system headers. The registry still has
rem them.
for %%V in ("%BDS%") do set "STUDIO_VERSION=%%~nxV"
findstr /c:"CBuilderIncludePath" "%APPDATA%\Embarcadero\BDS\%STUDIO_VERSION%\EnvOptions.proj" >nul 2>&1
if not errorlevel 1 goto build_cpp_examples
echo [build] EnvOptions.proj has no C++ paths; reading them from the registry.
for /f "usebackq delims=" %%I in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%ROOT%tools\Get-CppBuilderPath.ps1" -Name IncludePath`) do set "CBuilderIncludePath=%%I"
for /f "usebackq delims=" %%I in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%ROOT%tools\Get-CppBuilderPath.ps1" -Name LibraryPath`) do set "CBuilderLibraryPath=%%I"

:build_cpp_examples
for %%P in (
    "%ROOT%Examples\ViewerCppBuilderVCL\ViewerCppBuilderVCL.cbproj"
    "%ROOT%Examples\ViewerCppBuilderFMX\ViewerCppBuilderFMX.cbproj"
) do (
    msbuild "%%~P" /t:Build /p:Config=Release /p:Platform=Win64x /v:m
    if errorlevel 1 (
        echo.
        echo === C++BUILDER EXAMPLE BUILD FAILED: %%~nxP ===
        exit /b 1
    )
)

:update_dashboard
echo.
echo === Updating conformance dashboard ===
powershell -NoProfile -ExecutionPolicy Bypass -File "%ROOT%tools\Update-ConformanceDashboard.ps1"

if defined TESTS_FAILED (
    echo.
    echo === TESTS FAILED: see the suite results above ===
    exit /b 1
)

echo.
echo === Build succeeded ===
exit /b 0
