#requires -Version 7.0
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/Get-VerifiedQgisArchive.ps1"
$root = Split-Path $PSScriptRoot
$downloads = "$root/downloads"
$tools = "$root/tools"
$cmake = "$tools/cmake-3.31.10/cmake/data/bin/cmake.exe"
$deps = "$root/deps/OSGeo4W"
$lockfile = "$root/logs/osgeo4w-packages.csv"
if (!(Test-Path -LiteralPath $lockfile)) { throw "Missing OSGeo4W package lock file: $lockfile" }

if (!(Test-Path -LiteralPath $cmake)) {
    $archive = "$downloads/verified-cmake-3.31.10-py3-none-win_amd64.whl"
    Get-VerifiedQgisArchive -Path $archive `
        -Uri 'https://files.pythonhosted.org/packages/84/4b/e433ab430c580ec8e3d54cb2ec5c7ea76ae0b1e6ef2c2998c854f21d7780/cmake-3.31.10-py3-none-win_amd64.whl' `
        -Sha256 'F1EA1FE826355560E8976C3D5794D9357444209BC0E0D56676C71E6A571FD474'
    $destination = "$tools/cmake-3.31.10"
    $staging = "$destination.$PID.unpacking"
    New-Item -ItemType Directory -Force $staging | Out-Null
    [IO.Compression.ZipFile]::ExtractToDirectory($archive, $staging, $true)
    Move-Item -LiteralPath $staging -Destination $destination
}

if (!(Test-Path -LiteralPath "$tools/winflexbison/win_flex.exe") -or
    !(Test-Path -LiteralPath "$tools/winflexbison/win_bison.exe")) {
    $archive = "$downloads/winflexbison-upstream.zip"
    Get-VerifiedQgisArchive -Path $archive `
        -Uri 'https://github.com/lexxmark/winflexbison/releases/download/v2.5.25/win_flex_bison-2.5.25.zip' `
        -Sha256 '8D324B62BE33604B2C45AD1DD34AB93D722534448F55A16CA7292DE32B6AC135'
    Expand-Archive -LiteralPath $archive -DestinationPath "$tools/winflexbison" -Force
}

$receipt = "$root/logs/osgeo4w-configured.sha256"
$manifestHash = (Get-FileHash -LiteralPath $lockfile).Hash
$installed = Test-Path -LiteralPath $receipt
$installed = $installed -and (Get-Content -LiteralPath $receipt -TotalCount 1) -eq $manifestHash
$installed = $installed -and (Test-Path -LiteralPath "$deps/apps/Qt5/lib/cmake/Qt5/Qt5Config.cmake")
$installed = $installed -and (Test-Path -LiteralPath "$deps/apps/Python312/Scripts/sip-module.exe")
$installed = $installed -and (Test-Path -LiteralPath "$deps/bin/libpdal_plugin_reader_arrow.dll")
if (!$installed) {
    & "$PSScriptRoot/Install-QgisDependencies.ps1" -Locked
    Set-Content -LiteralPath $receipt -Encoding ascii -Value $manifestHash
}

$reader = "$deps/bin/libpdal_plugin_reader_arrow.dll"
$upstreamHash = 'C3FD68C042EAE2B5B3FC68E0FC0B73E896D104DF896369EA5A8478FAEE7C24C5'
$fixedHash = '0F6F168A71CBE061F1CE81EBF25340955C0216F871A96FF8B9C72C61F3054C2C'
$readerHash = (Get-FileHash -LiteralPath $reader).Hash
if ($readerHash -eq $upstreamHash) {
    $fixedReader = "$PSScriptRoot/pdal-arrow-reader/windows-x64/libpdal_plugin_reader_arrow.dll"
    if ((Get-FileHash -LiteralPath $fixedReader).Hash -ne $fixedHash) { throw 'SHA-256 mismatch in the patched PDAL Arrow reader.' }
    $backup = "$downloads/libpdal_plugin_reader_arrow.dll.osgeo4w-2.10.0-4"
    if (!(Test-Path -LiteralPath $backup)) {
        New-Item -ItemType Directory -Force $downloads | Out-Null
        Copy-Item -LiteralPath $reader -Destination $backup
    }
    Copy-Item -LiteralPath $fixedReader -Destination $reader -Force
    Write-Host 'Restored the Arrow 26-compatible PDAL reader.'
}
elseif ($readerHash -ne $fixedHash) {
    Write-Warning 'An existing PDAL Arrow reader with a different checksum was preserved.'
}
