<#
.SYNOPSIS
    Prints a C++Builder path list of the RAD Studio that rsvars.bat selected.

.DESCRIPTION
    The IDE keeps the C++ include and library paths in the registry and copies
    them into EnvOptions.proj, which msbuild reads. Started as Delphi only, it
    writes that file without them. This script reads a list from the registry
    and resolves the variables in it, so build.bat can hand it to msbuild.
#>
param(
    [Parameter(Mandatory)]
    [ValidateSet('IncludePath', 'LibraryPath')]
    [string]$Name,

    [string]$Platform = 'Win64x',

    [string]$Config = 'Release'
)

$ErrorActionPreference = 'Stop'

$studioVersion = Split-Path $env:BDS -Leaf
$key = "HKCU:\Software\Embarcadero\BDS\$studioVersion\C++\Paths\$Platform"
$pathList = (Get-ItemProperty -Path $key -Name $Name).$Name

$variables = @{
    BDS          = $env:BDS
    BDSINCLUDE   = $env:BDSINCLUDE
    BDSLIB       = Join-Path $env:BDS 'lib'
    BDSCOMMONDIR = $env:BDSCOMMONDIR
    Platform     = $Platform
    Config       = $Config
}

foreach ($variable in $variables.GetEnumerator()) {
    $reference = [regex]::Escape('$(' + $variable.Key + ')')
    $pathList = [regex]::Replace($pathList, $reference, { $variable.Value }, 'IgnoreCase')
}

# msbuild takes a value from the environment literally, so an entry with a
# variable that is not known here would never resolve.
$resolved = $pathList -split ';' | Where-Object { $_ -and $_ -notmatch '\$\(' }

$resolved -join ';'
