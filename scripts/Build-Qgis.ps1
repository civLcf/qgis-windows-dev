#requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateSet('Configure','Build','Install','All')][string]$Phase = 'All',
    [ValidateSet('Release','RelWithDebInfo')][string[]]$Configurations = @('Release','RelWithDebInfo'),
    [ValidateRange(1,8)][int]$BuildJobs = 2,
    [ValidateSet('Build','Rebuild','Clean')][string]$BuildTarget = 'Build'
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/Initialize-QgisEnvironment.ps1" -BuildTools
$source = Join-Path $QgisRoot 'src/QGIS-3.44.16'
$build = Join-Path $QgisRoot 'build/vs2022-x64'
$logs = Join-Path $QgisRoot 'logs'
$runId = Get-Date -Format 'yyyyMMdd-HHmmss'

$pythonExe = Join-Path $QgisDependencies 'bin/python.exe'
foreach ($requiredFile in @("$source/CMakeLists.txt", $QgisCMake, $QgisMSBuild, "$QgisQt/lib/cmake/Qt5/Qt5Config.cmake", $pythonExe)) {
    if (!(Test-Path $requiredFile -PathType Leaf)) { throw "Required file missing: $requiredFile" }
}

function Invoke-QgisLoggedCommand {
    param([string]$Executable, [string[]]$Arguments, [string]$Log)
    Write-Host "Log at $Log"
    & $Executable @Arguments 2>&1 | ForEach-Object { "$_" } | Tee-Object -FilePath $Log
    if ($LASTEXITCODE) { throw "$Executable exited with code $LASTEXITCODE. See $Log." }
}

if ($Phase -in @('Configure','All')) {
    $dep = $QgisDependencies.Replace('\','/')
    $qt = $QgisQt.Replace('\','/')
    $py = $QgisPython.Replace('\','/')
    $arguments = @(
        '-S', $source, '-B', $build, '-G', 'Visual Studio 17 2022', '-A', 'x64', '-T', 'v143,host=x64',
        "-DCMAKE_GENERATOR_INSTANCE=$QgisVisualStudio",
        '-DSHA=5a646c3dd81c90c01833ea00419321b705ddb47a',
        '-DCMAKE_CONFIGURATION_TYPES=Release;RelWithDebInfo',
        "-DCMAKE_INSTALL_PREFIX=$QgisPrefix",
        "-DCMAKE_PREFIX_PATH=$qt;$dep",
        "-DCMAKE_INCLUDE_PATH=$dep/include",
        "-DCMAKE_LIBRARY_PATH=$dep/lib;$qt/lib",
        "-DCMAKE_PROJECT_TOP_LEVEL_INCLUDES=$PSScriptRoot/QgisVisualStudio.cmake",
        '-DCMAKE_CXX_STANDARD=17', '-DCMAKE_CXX_STANDARD_REQUIRED=ON',
        '-DCMAKE_C_FLAGS_RELEASE=/O2 /Ob2 /DNDEBUG /Zi',
        '-DCMAKE_CXX_FLAGS_RELEASE=/O2 /Ob2 /DNDEBUG /Zi',
        '-DCMAKE_EXE_LINKER_FLAGS_RELEASE=/INCREMENTAL:NO /DEBUG:FULL /OPT:REF /OPT:ICF',
        '-DCMAKE_SHARED_LINKER_FLAGS_RELEASE=/INCREMENTAL:NO /DEBUG:FULL /OPT:REF /OPT:ICF',
        '-DCMAKE_MODULE_LINKER_FLAGS_RELEASE=/INCREMENTAL:NO /DEBUG:FULL /OPT:REF /OPT:ICF',
        '-DBUILD_WITH_QT6=OFF', '-DWITH_CORE=ON', '-DWITH_GUI=ON', '-DWITH_ANALYSIS=ON',
        '-DWITH_DESKTOP=ON', '-DWITH_PYTHON=ON', '-DWITH_BINDINGS=ON', '-DWITH_3D=ON',
        '-DWITH_POSTGRESQL=ON', '-DWITH_SPATIALITE=ON', '-DWITH_QSPATIALITE=ON',
        '-DWITH_PDAL=ON', '-DWITH_ORACLE=ON', '-DWITH_HANA=ON', '-DWITH_SERVER=ON',
        '-DSERVER_SKIP_ECW=ON', '-DWITH_CUSTOM_WIDGETS=ON', '-DUSE_CCACHE=OFF',
        '-DHAS_KDE_QT5_SMALL_CAPS_FIX=ON', '-DHAS_KDE_QT5_FONT_STRETCH_FIX=ON',
        "-DQt5_DIR=$qt/lib/cmake/Qt5", '-DQT_PLUGINS_DIR=qtplugins',
        "-DFLEX_EXECUTABLE=$QgisParserTools/win_flex.exe", "-DBISON_EXECUTABLE=$QgisParserTools/win_bison.exe",
        "-DPython_EXECUTABLE=$pythonExe", "-DPython_ROOT_DIR=$py",
        "-DPython_INCLUDE_DIR=$py/include", "-DPython_LIBRARY=$py/libs/python312.lib",
        "-DSIP_MODULE_EXECUTABLE=$py/Scripts/sip-module.exe",
        "-DPYUIC_PROGRAM=$py/Scripts/pyuic5.exe", "-DPYRCC_PROGRAM=$py/Scripts/pyrcc5.exe",
        "-DPROJ_INCLUDE_DIR=$dep/include", "-DPOSTGRES_INCLUDE_DIR=$dep/include",
        "-DGEOS_LIBRARY=$dep/lib/geos_c.lib", "-DSQLITE3_LIBRARY=$dep/lib/sqlite3_i.lib",
        "-DSPATIALITE_LIBRARY=$dep/lib/spatialite_i.lib", "-DSPATIALINDEX_LIBRARY=$dep/lib/spatialindex-64.lib",
        "-DFCGI_INCLUDE_DIR=$dep/include", "-DFCGI_LIBRARY=$dep/lib/libfcgi.lib",
        "-DQCA_INCLUDE_DIR=$qt/include/QtCrypto", "-DQCA_LIBRARY=$qt/lib/qca-qt5.lib",
        "-DQWT_LIBRARY=$qt/lib/qwt.lib", "-DQSCINTILLA_LIBRARY=$qt/lib/qscintilla2.lib"
    )
    if ($grassApp) { $arguments += "-DGRASS_PREFIX8=$($grassApp.FullName.Replace('\','/'))" }
    Invoke-QgisLoggedCommand $QgisCMake $arguments "$logs/configure-$runId.log"
}

if ($Phase -in @('Build','All')) {
    $solution = Get-ChildItem -LiteralPath $build -Filter '*.sln' | Select-Object -First 1
    if (!$solution) { throw "Visual Studio solution missing from $build." }
    foreach ($config in $Configurations) {
        $arguments = @($solution.FullName, "/t:$BuildTarget", "/p:Configuration=$config", '/p:Platform=x64',
            "/m:$BuildJobs", '/nr:false', '/v:minimal',
            "/flp:logfile=$logs/msbuild-$config-$runId-full.log;verbosity=normal;encoding=UTF-8")
        Invoke-QgisLoggedCommand $QgisMSBuild $arguments "$logs/msbuild-$config-$runId.log"
    }
}

if ($Phase -in @('Install','All')) {
    foreach ($config in $Configurations) {
        $configPrefix = (Join-Path $QgisRoot "install/$config").Replace('\','/')
        $arguments = @("-DCMAKE_INSTALL_PREFIX=$configPrefix", "-DCMAKE_INSTALL_CONFIG_NAME=$config",
            '-DCMAKE_WARN_ON_ABSOLUTE_INSTALL_DESTINATION=ON', '-P', (Join-Path $build 'cmake_install.cmake'))
        Invoke-QgisLoggedCommand $QgisCMake $arguments "$logs/install-$config-$runId.log"
    }
}
