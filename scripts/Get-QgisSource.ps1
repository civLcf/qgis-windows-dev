#requires -Version 7.0
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$archive = Join-Path $root 'downloads/qgis-github-3.44.16.tar.gz'
$source = Join-Path $root 'src/QGIS-3.44.16'
$hash = '07670B3BE977674FBE80F35A23240D0A43286D0EEB563AE3C6C4036BB025D848'
if (!(Test-Path $archive)) {
    $stage = "$archive.partial"
    Invoke-WebRequest -Uri 'https://codeload.github.com/qgis/QGIS/tar.gz/refs/tags/final-3_44_16' -OutFile $stage -TimeoutSec 600
    if ((Get-FileHash $stage).Hash -ne $hash) { throw 'QGIS archive checksum mismatch.' }
    Move-Item -LiteralPath $stage -Destination $archive
}
if ((Get-FileHash $archive).Hash -ne $hash) { throw 'QGIS archive checksum mismatch.' }
if (Test-Path $source) { throw "Source destination already exists: $source" }
New-Item -ItemType Directory $source | Out-Null
& tar.exe -xf $archive --strip-components=1 -C $source
if ($LASTEXITCODE) { throw 'Could not extract QGIS source archive.' }
Get-FileHash -LiteralPath $archive
