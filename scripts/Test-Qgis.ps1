#requires -Version 7.0
[CmdletBinding()]
param([ValidateSet('Release','RelWithDebInfo')][string]$Configuration = 'RelWithDebInfo')

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/Initialize-QgisEnvironment.ps1" -Configuration $Configuration
$profile = Join-Path $QgisRoot "profiles/smoke-$Configuration"
New-Item -ItemType Directory -Force $profile | Out-Null
$env:QGIS_CUSTOM_CONFIG_PATH = $profile
$env:QT_QPA_PLATFORM = 'offscreen'
$env:QGIS_TEST_WORKDIR = $profile
$log = Join-Path $QgisRoot "logs/smoke-$Configuration-$(Get-Date -Format yyyyMMdd-HHmmss).log"
& "$QgisDependencies/bin/python.exe" "$PSScriptRoot/qgis-smoke.py" 2>&1 | Tee-Object -FilePath $log
if ($LASTEXITCODE) { throw "QGIS smoke test failed. See $log" }
