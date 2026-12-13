#requires -Version 7.0
[CmdletBinding()]
param([ValidateSet('Release','RelWithDebInfo')][string]$Configuration = 'RelWithDebInfo', [switch]$VisualStudio)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/Initialize-QgisEnvironment.ps1" -Configuration $Configuration -BuildTools:$VisualStudio
if ($VisualStudio) {
    $solution = Get-ChildItem "$QgisRoot/build/vs2022-x64" -Filter '*.sln' | Select-Object -First 1
    if (!$solution) { throw 'The Visual Studio solution has not been generated.' }
    Start-Process -FilePath "$QgisVisualStudio/Common7/IDE/devenv.exe" -ArgumentList ('"{0}"' -f $solution.FullName)
    return
}

$exe = @("$QgisPrefix/bin/qgis.exe", "$QgisPrefix/bin/qgis-bin.exe") |
    Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } | Select-Object -First 1
if (!$exe) { throw "QGIS Desktop has not been installed to $QgisPrefix." }
$profile = Join-Path $QgisRoot "profiles/$Configuration"
New-Item -ItemType Directory -Force $profile | Out-Null
$logBase = Join-Path $QgisRoot "logs/qgis-start-$Configuration-$(Get-Date -Format yyyyMMdd-HHmmss)"
$launchOptions = @{
    FilePath = $exe
    WorkingDirectory = (Split-Path $exe)
    ArgumentList = ('--profiles-path "{0}"' -f $profile)
    RedirectStandardOutput = "$logBase-stdout.txt"
    RedirectStandardError = "$logBase-stderr.txt"
    PassThru = $true
}
Start-Process @launchOptions
