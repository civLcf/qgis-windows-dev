#requires -Version 7.0
[CmdletBinding()]
param([ValidateSet('Release','RelWithDebInfo')][string]$Configuration = 'RelWithDebInfo', [switch]$BuildTools)

$ErrorActionPreference = 'Stop'
$QgisRoot = Split-Path $PSScriptRoot
$QgisDependencies = Join-Path $QgisRoot 'deps/OSGeo4W'
$QgisQt = Join-Path $QgisDependencies 'apps/Qt5'
$QgisPython = Join-Path $QgisDependencies 'apps/Python312'
$QgisPrefix = Join-Path $QgisRoot "install/$Configuration"
$QgisCMake = Join-Path $QgisRoot 'tools/cmake-3.31.10/cmake/data/bin/cmake.exe'
$QgisParserTools = Join-Path $QgisRoot 'tools/winflexbison'

if ($BuildTools) {
    $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
    $QgisVisualStudio = & $vswhere -latest -version '[17.0,18.0)' -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    if (!$QgisVisualStudio) { throw 'Visual Studio 2022 with x64 C++ tools is required.' }
    $QgisMSBuild = Join-Path $QgisVisualStudio 'MSBuild/Current/Bin/amd64/MSBuild.exe'
    $devCommand = Join-Path $QgisVisualStudio 'Common7/Tools/VsDevCmd.bat'
    $variables = & cmd.exe /d /c ('call "{0}" -no_logo -arch=x64 -host_arch=x64 >nul && set' -f $devCommand)
    if ($LASTEXITCODE) { throw 'VsDevCmd.bat could not initialize the x64 toolchain.' }
    foreach ($entry in $variables) {
        if ($entry -match '^([^=]+)=(.*)$') { [Environment]::SetEnvironmentVariable($Matches[1], $Matches[2], 'Process') }
    }
}

$runtimeDirectories = @("$QgisPrefix/bin", "$QgisQt/bin", "$QgisPython", "$QgisPython/Scripts", "$QgisDependencies/bin", $QgisParserTools)
$grassApp = Get-ChildItem "$QgisDependencies/apps/grass" -Directory -ErrorAction SilentlyContinue |
    Where-Object { Test-Path "$($_.FullName)/include/grass/gis.h" } | Sort-Object Name -Descending | Select-Object -First 1
if ($grassApp) {
    $runtimeDirectories += @("$($grassApp.FullName)/bin", "$($grassApp.FullName)/lib")
    $env:GISBASE = $grassApp.FullName
    $env:GRASS_CONFIG_DIR = Join-Path $QgisRoot 'profiles/grass'
    New-Item -ItemType Directory -Force "$env:GRASS_CONFIG_DIR/GRASS8" | Out-Null
}
if ($BuildTools) {
    $oldOSGeo = 'F:\OSGeo4W64'
    $pathEntries = $env:PATH -split ';' | Where-Object {
        $_ -and !$_.Trim('"').StartsWith("$oldOSGeo\", [StringComparison]::OrdinalIgnoreCase) -and $_.Trim('"') -ne $oldOSGeo
    }
} else {
    $pathEntries = @("$env:WINDIR\System32", $env:WINDIR, "$env:WINDIR\System32\Wbem")
}
$env:PATH = (($runtimeDirectories + $pathEntries | Select-Object -Unique) -join ';').Replace('/','\')
$env:OSGEO4W_ROOT = $QgisDependencies
$env:LIB_DIR = $QgisDependencies
$env:QGIS_PREFIX_PATH = $QgisPrefix.Replace('\','/')
$env:PYTHONHOME = $QgisPython
$env:PYTHONPATH = "$QgisPrefix/python;$QgisPrefix/python/plugins"
$env:PYTHONNOUSERSITE = '1'
$env:PYTHONUTF8 = '1'
$env:QT_PLUGIN_PATH = "$QgisPrefix/qtplugins;$QgisQt/plugins"
$env:GDAL_DATA = "$QgisDependencies/apps/gdal/share/gdal"
$env:GDAL_DRIVER_PATH = "$QgisDependencies/apps/gdal/lib/gdalplugins"
$env:PROJ_DATA = "$QgisDependencies/share/proj"
$env:PROJ_LIB = $env:PROJ_DATA
$env:PDAL_DRIVER_PATH = "$QgisDependencies/bin"
$env:CURL_CA_BUNDLE = "$QgisDependencies/bin/curl-ca-bundle.crt"
$env:SSL_CERT_FILE = $env:CURL_CA_BUNDLE
$env:SSL_CERT_DIR = "$QgisDependencies/apps/openssl/certs"
$env:OPENSSL_ENGINES = "$QgisDependencies/lib/engines-3"
