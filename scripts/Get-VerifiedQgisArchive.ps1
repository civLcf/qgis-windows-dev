function Get-VerifiedQgisArchive {
    param([string]$Uri, [string]$Path, [string]$Sha256)

    if (Test-Path -LiteralPath $Path) {
        if ((Get-FileHash -LiteralPath $Path).Hash -ne $Sha256) {
            throw "SHA-256 mismatch in existing archive: $Path"
        }
        return
    }

    New-Item -ItemType Directory -Force (Split-Path $Path) | Out-Null
    $partial = "$Path.$PID.partial"
    $ProgressPreference = 'SilentlyContinue'
    try {
        Write-Host "Downloading $Uri"
        for ($attempt = 1; $attempt -le 3; $attempt++) {
            try {
                Invoke-WebRequest -UseBasicParsing -Uri $Uri -OutFile $partial -TimeoutSec 600 -ErrorAction Stop
                break
            }
            catch {
                if ($attempt -eq 3) { throw }
                Write-Warning $_.Exception.Message
            }
        }
        if ((Get-FileHash -LiteralPath $partial).Hash -ne $Sha256) { throw "SHA-256 mismatch: $Uri" }
        Move-Item -LiteralPath $partial -Destination $Path
    }
    finally {
        if (Test-Path -LiteralPath $partial) { Remove-Item -LiteralPath $partial }
    }
}
