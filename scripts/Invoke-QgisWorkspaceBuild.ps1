#requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateSet('Release', 'RelWithDebInfo')][string]$Configuration = 'Release',
    [ValidateSet('Build', 'Rebuild', 'Clean')][string]$Target = 'Build'
)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$build = "$root/build/vs2022-x64"
$cache = "$build/CMakeCache.txt"
$nativeSolution = "$build/qgis.sln"
$buildScript = "$PSScriptRoot/Build-Qgis.ps1"
New-Item -ItemType Directory -Force "$root/build", "$root/logs" | Out-Null
$buildLock = [IO.File]::Open("$root/build/.solution-build.lock", 'OpenOrCreate', 'ReadWrite', 'None')
try {
    if ($Target -ne 'Clean') {
        & "$PSScriptRoot/Restore-QgisDependencies.ps1"
    }

    if (Test-Path -LiteralPath $cache) {
        $cachedSource = (Select-String -LiteralPath $cache -Pattern '^CMAKE_HOME_DIRECTORY:INTERNAL=(.+)$').Matches.Groups[1].Value
        $cachedBuild = (Select-String -LiteralPath $cache -Pattern '^CMAKE_CACHEFILE_DIR:INTERNAL=(.+)$').Matches.Groups[1].Value
        if ($cachedSource -ine "$root/src/QGIS-3.44.16".Replace('\', '/') -or $cachedBuild -ine $build.Replace('\', '/')) {
            throw "Generated build files belong to another directory. Move $build aside and build QGIS.sln again."
        }
    }

    if ($Target -ne 'Clean') {
        if (!(Test-Path -LiteralPath "$root/src/QGIS-3.44.16/CMakeLists.txt")) {
            throw 'The repository is missing src/QGIS-3.44.16. Check out the full source tree before building.'
        }
        if (!(Test-Path -LiteralPath $nativeSolution) -or !(Test-Path -LiteralPath $cache)) {
            & $buildScript -Phase Configure -Configurations $Configuration
        }
    }
    if (Test-Path -LiteralPath $nativeSolution) {
        & $buildScript -Phase Build -Configurations $Configuration -BuildTarget $Target
    }
}
finally {
    $buildLock.Dispose()
}
