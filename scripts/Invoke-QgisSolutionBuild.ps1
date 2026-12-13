[CmdletBinding()]
param(
    [ValidateSet('Release', 'RelWithDebInfo')][string]$Configuration = 'Release',
    [ValidateSet('Build', 'Rebuild', 'Clean')][string]$Target = 'Build'
)

$ErrorActionPreference = 'Stop'
$env:PSModulePath = "$PSHOME\Modules;$env:PSModulePath"
$root = Split-Path $PSScriptRoot
if ($Target -eq 'Clean' -and !(Test-Path -LiteralPath "$root/build/vs2022-x64/qgis.sln")) { exit 0 }

try {
    $powerShellHome = "$root/tools/PowerShell-7.4.13"
    $powerShell = "$powerShellHome/pwsh.exe"
    if (!(Test-Path -LiteralPath $powerShell)) {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        . "$PSScriptRoot/Get-VerifiedQgisArchive.ps1"
        $archive = "$root/downloads/PowerShell-7.4.13-win-x64.zip"
        Get-VerifiedQgisArchive -Path $archive `
            -Uri 'https://github.com/PowerShell/PowerShell/releases/download/v7.4.13/PowerShell-7.4.13-win-x64.zip' `
            -Sha256 '8FB52D2172D285B230C2857A90BA4DD28ECF6477BA4A91F91B6854A647B33B65'
        $staging = "$powerShellHome.$PID.unpacking"
        Expand-Archive -LiteralPath $archive -DestinationPath $staging -Force
        Move-Item -LiteralPath $staging -Destination $powerShellHome
    }
    & $powerShell -NoLogo -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot/Invoke-QgisWorkspaceBuild.ps1" `
        -Configuration $Configuration -Target $Target
    exit $LASTEXITCODE
}
catch {
    Write-Error -ErrorAction Continue $_
    exit 1
}
