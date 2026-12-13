#requires -Version 7.0
[CmdletBinding()]
param([ValidateRange(1, 16)][int]$DownloadsInParallel = 8, [switch]$Locked)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$downloadRoot = Join-Path $root 'downloads'
$logRoot = Join-Path $root 'logs'
$prefix = Join-Path $root 'deps/OSGeo4W'
$baseUrl = 'https://download.osgeo.org/osgeo4w/v2'
$manifest = Join-Path $logRoot 'osgeo4w-packages.csv'
$metadata = Join-Path $downloadRoot 'osgeo-setup.ini'

$requiredPackages = @('qgis-ltr-deps', 'qt5-tools', 'libtiff-devel')
$knownPackages = if (Test-Path $manifest) { (Import-Csv $manifest).Name } else { @() }
if ($requiredPackages | Where-Object { $_ -notin $knownPackages }) {
    if ($Locked) { throw "Incomplete OSGeo4W package lock file: $manifest" }
    if (!(Test-Path $metadata)) {
        & curl.exe -fSL --retry 3 "$baseUrl/x86_64/setup.ini" -o $metadata
        if ($LASTEXITCODE) { throw 'Failed to download OSGeo4W repository index.' }
    }
    $packages = @{}
    foreach ($block in ((Get-Content -Raw $metadata) -split '(?m)(?=^@ )')) {
        $lines = $block -split '\r?\n'
        if ($lines[0] -notmatch '^@ (\S+)$') { continue }
        $name = $Matches[1]
        $current = ($block -split '(?m)^\[')[0]
        $requires = [regex]::Match($current, '(?m)^requires: ([^\r\n]+)').Groups[1].Value
        $version = [regex]::Match($current, '(?m)^version: ([^\r\n]+)').Groups[1].Value
        $archive = [regex]::Match($current, '(?m)^install: (x86_64/release/[^\s]+) (\d+) ([0-9a-f]+)')
        if (!$archive.Success) { continue }
        $packages[$name] = [pscustomobject]@{
            Name = $name
            Version = $version
            Archive = $archive.Groups[1].Value
            Bytes = [long]$archive.Groups[2].Value
            Hash = $archive.Groups[3].Value
            Requires = @($requires -split '\s+' | Where-Object { $_ })
        }
    }

    $pending = [System.Collections.Generic.Queue[string]]::new()
    $visited = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($name in ($requiredPackages + $packages['qgis-ltr-common'].Requires)) {
        $pending.Enqueue($name)
    }
    while ($pending.Count) {
        $name = $pending.Dequeue()
        if (!$visited.Add($name)) { continue }
        if (!$packages.ContainsKey($name)) { throw "Package missing from OSGeo4W index: $name" }
        foreach ($requirement in $packages[$name].Requires) { $pending.Enqueue($requirement) }
    }
    if ($visited.Contains('msinttypes') -or ($visited -match '^(qt6|qgis-ltr-common)$')) {
        throw 'Unexpected package in Qt5 development dependency closure.'
    }
    $visited | Sort-Object | ForEach-Object { $packages[$_] } |
        Select-Object Name,Version,Archive,Bytes,Hash | Export-Csv -NoTypeInformation $manifest
}

$entries = Import-Csv $manifest
$cache = Join-Path $downloadRoot 'osgeo-cache'
$entries | ForEach-Object -ErrorVariable downloadErrors -ThrottleLimit $DownloadsInParallel -Parallel {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'
    $path = Join-Path $using:cache $_.Archive
    $algorithm = switch ($_.Hash.Length) { 32 { 'MD5' } 64 { 'SHA256' } 128 { 'SHA512' } default { throw 'Unsupported hash' } }
    if ((Test-Path $path) -and (Get-Item $path).Length -eq [long]$_.Bytes -and
        (Get-FileHash -Algorithm $algorithm $path).Hash -eq $_.Hash) { return }

    New-Item -ItemType Directory -Force (Split-Path $path) | Out-Null
    $partial = "$path.fetch"
    $url = "$using:baseUrl/$($_.Archive)"
    $downloaded = $false
    for ($attempt = 1; $attempt -le 5; $attempt++) {
        try { Invoke-WebRequest -Uri $url -OutFile $partial -TimeoutSec 100 }
        catch { Write-Warning "$($_.Exception.Message) [$url]" }
        if ((Test-Path $partial) -and (Get-Item $partial).Length -eq [long]$_.Bytes -and
            (Get-FileHash -Algorithm $algorithm $partial).Hash -eq $_.Hash) {
            Move-Item -Force -LiteralPath $partial -Destination $path
            Write-Output "$($_.Name) $($_.Version)"
            $downloaded = $true
            break
        }
    }
    if (!$downloaded) { throw "Could not download and verify $url" }
}
if ($downloadErrors) { throw 'One or more locked OSGeo4W packages could not be restored.' }

New-Item -ItemType Directory -Force $prefix | Out-Null
$installed = Join-Path $prefix '.qgis-extracted.txt'
$legacyReceipt = Join-Path $logRoot 'osgeo4w-extracted.txt'
if (!(Test-Path -LiteralPath $installed) -and (Test-Path -LiteralPath $legacyReceipt) -and
    (Test-Path -LiteralPath "$prefix/apps/Qt5/lib/cmake/Qt5/Qt5Config.cmake") -and
    (Test-Path -LiteralPath "$prefix/apps/Python312/Scripts/sip-module.exe")) {
    Copy-Item -LiteralPath $legacyReceipt -Destination $installed
}
$extracted = if (Test-Path -LiteralPath $installed) { Get-Content -LiteralPath $installed }
$cmake = Join-Path $root 'tools/cmake-3.31.10/cmake/data/bin/cmake.exe'
if (!(Test-Path -LiteralPath $cmake)) { throw "CMake is required to extract the OSGeo4W packages: $cmake" }
Push-Location -LiteralPath $prefix
try {
    foreach ($entry in $entries) {
        if ($entry.Archive -in $extracted) { continue }
        $archive = Join-Path $cache $entry.Archive
        & $cmake -E tar xf $archive
        if ($LASTEXITCODE) { throw "Extraction failed for $archive" }
        Add-Content -LiteralPath $installed -Value $entry.Archive
    }
}
finally { Pop-Location }

$qtConfiguration = Join-Path $prefix 'apps/Qt5/bin/qt.conf'
$originalQtConfiguration = "$qtConfiguration.osgeo4w"
if (!(Test-Path $originalQtConfiguration)) {
    Copy-Item -LiteralPath $qtConfiguration -Destination $originalQtConfiguration
}
@'
[Paths]
Prefix=..
Binaries=bin
Plugins=plugins
Libraries=lib
Translations=translations
Headers=include
Documentation=doc
'@ | Set-Content -LiteralPath $qtConfiguration -Encoding ascii

# The postinstall scripts for these packages relocate Python launcher shims.
$env:OSGEO4W_ROOT = $prefix
$env:OSGEO4W_ROOT_MSYS = $prefix.Replace('\','/')
$env:PATH = "$prefix\bin;$env:PATH"
Push-Location $prefix
try {
    foreach ($package in 'python3-sip', 'python3-pyqt5', 'python3-pyqt-builder', 'python3-gdal') {
        $postinstall = Join-Path $prefix "etc/postinstall/$package.bat"
        if (!(Test-Path $postinstall)) { throw "Missing postinstall script: $postinstall" }
        & cmd.exe /d /c ('call "{0}"' -f $postinstall)
        if ($LASTEXITCODE) { throw "Postinstall failed for $package" }
    }
}
finally { Pop-Location }
