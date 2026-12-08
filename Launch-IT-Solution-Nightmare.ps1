# IT Solution Nightmare v2.0 - verified PowerShell bootstrapper
# Copyright (c) 2026 Riaz Hussain x Snowleopard Pakistan
# This launcher downloads the official script, verifies its SHA-256 hash,
# and starts it as a real .ps1 file with Administrator privileges.

& {
    $ErrorActionPreference = 'Stop'

    $scriptUrl = 'https://raw.githubusercontent.com/sudoriazhussain/IT-Solution-Nightmare-v1.0/main/IT-Solution-Nightmare.ps1'
    $expectedSha256 = '1CB4FCCF7FB22C8B98A54003F2E756AE17586FCF0452846FABD09BD6F91FFC73'

    try {
        # Ensure TLS 1.2 is used when downloading from GitHub (Windows PowerShell 5.1).
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

        $downloadFolder = Join-Path $env:TEMP 'IT-Solution-Nightmare'
        $scriptPath = Join-Path $downloadFolder 'IT-Solution-Nightmare.ps1'

        if (-not (Test-Path -LiteralPath $downloadFolder -PathType Container)) {
            New-Item -Path $downloadFolder -ItemType Directory -Force | Out-Null
        }

        Write-Host 'Downloading IT Solution Nightmare...' -ForegroundColor Cyan
        Invoke-WebRequest -Uri $scriptUrl -OutFile $scriptPath -UseBasicParsing

        $actualSha256 = (Get-FileHash -LiteralPath $scriptPath -Algorithm SHA256).Hash
        if ($actualSha256 -ne $expectedSha256) {
            Remove-Item -LiteralPath $scriptPath -Force -ErrorAction SilentlyContinue
            throw 'SHA-256 verification failed. The downloaded script was NOT executed. Check the repository file and launcher version.'
        }

        Unblock-File -LiteralPath $scriptPath

        $windowsPowerShell = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
        if (-not (Test-Path -LiteralPath $windowsPowerShell -PathType Leaf)) {
            throw 'Windows PowerShell 5.1 could not be found.'
        }

        $argumentString = '-NoProfile -ExecutionPolicy Bypass -File "' + $scriptPath + '"'
        Write-Host 'Checksum verified. Requesting Administrator permission...' -ForegroundColor Green
        Start-Process -FilePath $windowsPowerShell -Verb RunAs -ArgumentList $argumentString -ErrorAction Stop | Out-Null
        Write-Host 'IT Solution Nightmare has been launched. Approve the Windows UAC prompt.' -ForegroundColor Green
    }
    catch {
        Write-Host ('IT Solution Nightmare launcher failed: ' + $_.Exception.Message) -ForegroundColor Red
        throw
    }
}
