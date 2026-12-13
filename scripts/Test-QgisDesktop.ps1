#requires -Version 7.0
[CmdletBinding()]
param([ValidateSet('Release','RelWithDebInfo')][string]$Configuration = 'RelWithDebInfo')

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/Initialize-QgisEnvironment.ps1" -Configuration $Configuration
$testRoot = Join-Path $QgisRoot "profiles/desktop-test-$Configuration"
$logBase = Join-Path $QgisRoot "logs/qgis-desktop-$Configuration-$(Get-Date -Format yyyyMMdd-HHmmss)"
$layer = Join-Path $testRoot 'sample-point.geojson'
New-Item -ItemType Directory -Force $testRoot | Out-Null
if (!(Test-Path $layer)) {
    '{"type":"FeatureCollection","features":[{"type":"Feature","properties":{"name":"Workspace verification"},"geometry":{"type":"Point","coordinates":[103.8198,1.3521]}}]}' |
        Set-Content -LiteralPath $layer -Encoding utf8
}

$env:QT_FORCE_STDERR_LOGGING = '1'
$env:QGIS_DESKTOP_TEST_RESULT = "$logBase.json"
$arguments = @('--nologo', '--noversioncheck', '--profiles-path', ('"{0}"' -f $testRoot),
    '--profile', 'qgis-desktop-test', '--code', ('"{0}"' -f "$PSScriptRoot/qgis-desktop-smoke.py"), ('"{0}"' -f $layer))
$launchOptions = @{
    FilePath = "$QgisPrefix/bin/qgis.exe"
    WorkingDirectory = "$QgisPrefix/bin"
    ArgumentList = $arguments
    RedirectStandardOutput = "$logBase-stdout.txt"
    RedirectStandardError = "$logBase-stderr.txt"
    PassThru = $true
}
$desktop = Start-Process @launchOptions

$deadline = (Get-Date).AddMinutes(2)
do {
    if ($desktop.HasExited) { throw "QGIS Desktop exited with code $($desktop.ExitCode). See $logBase-stderr.txt." }
    if (Test-Path -LiteralPath $env:QGIS_DESKTOP_TEST_RESULT) {
        $result = Get-Content -LiteralPath $env:QGIS_DESKTOP_TEST_RESULT -Raw | ConvertFrom-Json
        if (!$result.window_visible -or $result.vector_features.'sample-point' -ne 1) {
            throw "Desktop window or sample layer check failed. See $env:QGIS_DESKTOP_TEST_RESULT."
        }
        $result
        return
    }
    Start-Sleep -Seconds 1
} while ((Get-Date) -lt $deadline)
throw "Desktop process $($desktop.Id) did not return a verification result. See $logBase-stderr.txt."
