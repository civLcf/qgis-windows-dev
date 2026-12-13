#requires -Version 7.0
[CmdletBinding()]
param([switch]$Deploy)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/Initialize-QgisEnvironment.ps1" -BuildTools

$build = Join-Path $QgisRoot 'build/pdal-arrow-reader'
$log = Join-Path $QgisRoot 'logs'
$stamp = Get-Date -Format yyyyMMdd-HHmmss
& $QgisCMake -S "$PSScriptRoot/pdal-arrow-reader" -B $build -G 'Visual Studio 17 2022' -A x64 -T 'v143,host=x64' "-DCMAKE_GENERATOR_INSTANCE=$QgisVisualStudio" 2>&1 |
    Tee-Object "$log/pdal-arrow-configure-$stamp.log"
if ($LASTEXITCODE) { throw 'PDAL Arrow reader configuration failed.' }
& $QgisMSBuild "$build/PdalArrowReader.sln" /p:Configuration=RelWithDebInfo /p:Platform=x64 /nr:false /v:minimal 2>&1 |
    Tee-Object "$log/pdal-arrow-build-$stamp.log"
if ($LASTEXITCODE) { throw 'PDAL Arrow reader compilation failed.' }

if ($Deploy) {
    $artifactDirectory = Join-Path $build 'RelWithDebInfo'
    $name = 'libpdal_plugin_reader_arrow.dll'
    $artifact = Join-Path $artifactDirectory $name
    $previousDriverPath = $env:PDAL_DRIVER_PATH
    try {
        $env:PDAL_DRIVER_PATH = $artifactDirectory
        foreach ($extension in 'parquet','feather') {
            $sample = Join-Path $QgisRoot "src/PDAL-2.10.0-arrow-fix/test/data/arrow/autzen-utm.$extension"
            $report = & "$QgisDependencies/bin/pdal.exe" info --driver readers.arrow --stats $sample
            if ($LASTEXITCODE) { throw "The rebuilt reader failed on the $extension fixture." }
            $report | Set-Content "$log/pdal-arrow-reader-$extension.json"
            $count = ($report | ConvertFrom-Json).stats.statistic[0].count
            if ($count -ne 1065) { throw "Unexpected point count for the $extension fixture: $count." }
            Write-Host "$extension fixture: $count points."
        }
    } finally {
        $env:PDAL_DRIVER_PATH = $previousDriverPath
    }

    $destination = Join-Path $QgisDependencies "bin/$name"
    $originalHash = 'C3FD68C042EAE2B5B3FC68E0FC0B73E896D104DF896369EA5A8478FAEE7C24C5'
    $currentHash = (Get-FileHash -LiteralPath $destination).Hash
    $builtHash = (Get-FileHash -LiteralPath $artifact).Hash
    $receipt = Join-Path $log 'pdal-arrow-reader-installed.sha256'
    if ($currentHash -eq $builtHash) { return }
    $previousBuiltHash = if (Test-Path $receipt) { (Get-Content -LiteralPath $receipt -Raw).Trim() }
    if ($currentHash -ne $originalHash -and $currentHash -ne $previousBuiltHash) {
        throw "The destination differs from both the OSGeo4W package and the last deployed build: $destination"
    }
    $backup = Join-Path $QgisRoot "downloads/$name.osgeo4w-2.10.0-4"
    if (!(Test-Path $backup)) {
        if ($currentHash -ne $originalHash) { throw 'The original OSGeo4W DLL backup is absent.' }
        Copy-Item -LiteralPath $destination -Destination $backup
    }
    if ((Get-FileHash -LiteralPath $backup).Hash -ne $originalHash) { throw 'The original DLL backup checksum is incorrect.' }
    $staged = "$destination.$([guid]::NewGuid()).staged"
    Copy-Item -LiteralPath $artifact -Destination $staged
    Move-Item -LiteralPath $staged -Destination $destination -Force
    Set-Content -LiteralPath $receipt -Value $builtHash -Encoding ascii
    Write-Host "Installed $destination"
}
