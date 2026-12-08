#requires -Version 5.1
<#
.SYNOPSIS
    IT Solution Nightmare - Windows IT Troubleshooting & Repair Suite

.DESCRIPTION
    Original, local-first Windows 10/11 diagnostic and repair utility.
    Designed for Windows PowerShell 5.1 and PowerShell 7 on Windows.

    Safety boundary:
      - No intentional deletion of personal user data.
      - No formatting/partitioning/diskpart/destructive boot operations.
      - No BCD/EFI/WinRE/installation-media modification.
      - No credential, browser secret, token, cookie, or private-key collection.
      - No telemetry or remote log upload.

.NOTES
    Project: IT Solution Nightmare
    Creator: Riaz Hussain x Snowleopard Pakistan
    Copyright © 2026 Riaz Hussain x Snowleopard Pakistan
    All rights reserved.
    Version: 2.0

    This implementation is original and does not copy source code from
    third-party repositories. Architectural inspiration: modular functions,
    reusable console tooling, helpdesk automation, logging and compatibility
    handling.
#>

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Continue'

$script:AppName = 'IT Solution Nightmare'
$script:AppVersion = '2.0'
$script:Creator = 'Riaz Hussain x Snowleopard Pakistan'
$script:Copyright = 'Copyright © 2026 Riaz Hussain x Snowleopard Pakistan. All rights reserved.'
$script:RootPath = Join-Path $env:ProgramData 'ITSolutionNightmare'
$script:LogPath = Join-Path $script:RootPath 'Logs'
$script:ReportPath = Join-Path $script:RootPath 'Reports'
$script:StatePath = Join-Path $script:RootPath 'State'
$script:CurrentLog = $null
$script:Results = New-Object System.Collections.ArrayList
$script:Session = [ordered]@{
    StartTime = Get-Date
    RestorePointAttempted = $false
    RestorePointCreated = $false
    RestartRequired = $false
    RestartScheduledByTool = $false
    ChkdskScheduled = $false
    SfcResult = 'Not run'
    DismCheckHealth = 'Not run'
    DismScanHealth = 'Not run'
    DismRestoreHealth = 'Not run'
    WindowsUpdateResult = 'Not run'
    NetworkResult = 'Not run'
    DiskResult = 'Not run'
    DeviceResult = 'Not run'
}

function Ensure-Directory {
    param([Parameter(Mandatory)][string]$Path)
    try {
        if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
            New-Item -ItemType Directory -Path $Path -Force -ErrorAction Stop | Out-Null
        }
        return $true
    } catch {
        Write-Host ("Unable to create directory: {0}" -f $Path) -ForegroundColor Red
        Write-Host $_.Exception.Message -ForegroundColor Red
        return $false
    }
}

function Initialize-Environment {
    [void](Ensure-Directory -Path $script:RootPath)
    [void](Ensure-Directory -Path $script:LogPath)
    [void](Ensure-Directory -Path $script:ReportPath)
    [void](Ensure-Directory -Path $script:StatePath)
}

function New-RepairLog {
    Initialize-Environment
    $stamp = Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'
    $script:CurrentLog = Join-Path $script:LogPath ("ITSolutionNightmare_{0}.log" -f $stamp)
    try {
        Add-Content -LiteralPath $script:CurrentLog -Value ("=" * 72) -ErrorAction Stop
        Add-Content -LiteralPath $script:CurrentLog -Value ("{0} v{1}" -f $script:AppName,$script:AppVersion)
        Add-Content -LiteralPath $script:CurrentLog -Value $script:Copyright
        Add-Content -LiteralPath $script:CurrentLog -Value ("Session started: {0}" -f (Get-Date -Format 's'))
        Add-Content -LiteralPath $script:CurrentLog -Value ("PowerShell: {0}" -f $PSVersionTable.PSVersion)
        Add-Content -LiteralPath $script:CurrentLog -Value ("Computer: {0}" -f $env:COMPUTERNAME)
        Add-Content -LiteralPath $script:CurrentLog -Value ("=" * 72)
    } catch {
        Write-Host "WARNING: Logging could not be initialized." -ForegroundColor Yellow
    }
}

function Write-Log {
    param(
        [Parameter(Mandatory)][string]$Message,
        [ValidateSet('INFO','START','RUNNING','SUCCESS','WARNING','FAILED','SKIPPED')][string]$Level = 'INFO'
    )
    $line = "[{0}] [{1}] {2}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'),$Level,$Message
    if ($script:CurrentLog) {
        try { Add-Content -LiteralPath $script:CurrentLog -Value $line -ErrorAction SilentlyContinue } catch {}
    }
}

function Write-Status {
    param(
        [Parameter(Mandatory)][ValidateSet('START','RUNNING','SUCCESS','WARNING','FAILED','SKIPPED')][string]$State,
        [Parameter(Mandatory)][string]$Message
    )
    $color = @{
        START='Cyan'; RUNNING='Gray'; SUCCESS='Green'; WARNING='Yellow'; FAILED='Red'; SKIPPED='DarkYellow'
    }[$State]
    Write-Host ("[{0}] {1}" -f $State,$Message) -ForegroundColor $color
    Write-Log -Message $Message -Level $State
}

function Add-Result {
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][ValidateSet('Success','Warning','Failed','Skipped')][string]$Status,
        [string]$Details = '',
        [int]$ExitCode = 0,
        [double]$DurationSeconds = 0
    )
    [void]$script:Results.Add([pscustomobject]@{
        Time = Get-Date
        Name = $Name
        Status = $Status
        Details = $Details
        ExitCode = $ExitCode
        DurationSeconds = [math]::Round($DurationSeconds,2)
    })
}

function Write-ITSNHeader {
    param([switch]$Clear)
    if ($Clear) { Clear-Host }
    Write-Host ''
    Write-Host ('=' * 60) -ForegroundColor DarkCyan
    Write-Host '              IT SOLUTION NIGHTMARE v2.0' -ForegroundColor Cyan
    Write-Host '            by Riaz Hussain x Snowleopard Pakistan' -ForegroundColor Cyan
    Write-Host ('=' * 60) -ForegroundColor DarkCyan
    Write-Host 'Windows IT Troubleshooting & Repair Suite' -ForegroundColor White
    Write-Host ''
}

function Test-AdminPrivileges {
    try {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        $principal = New-Object Security.Principal.WindowsPrincipal($id)
        return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch {
        return $false
    }
}

function Restart-AsAdministrator {
    if (Test-AdminPrivileges) { return $true }

    Write-Status START 'Administrator privileges are required for repair operations.'
    Write-Host 'A Windows UAC prompt will appear. Choose Yes to continue.' -ForegroundColor Yellow

    try {
        $hostExe = Join-Path $PSHOME 'pwsh.exe'
        if (-not (Test-Path -LiteralPath $hostExe -PathType Leaf)) {
            $hostExe = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
        }
        if (-not (Test-Path -LiteralPath $hostExe -PathType Leaf)) {
            throw 'No supported PowerShell executable was found.'
        }

        $argumentString = '-NoProfile -ExecutionPolicy Bypass -File "' + $PSCommandPath + '"'
        Start-Process -FilePath $hostExe -Verb RunAs -ArgumentList $argumentString -ErrorAction Stop | Out-Null
        Write-Status SUCCESS 'Elevated copy started. Closing the non-elevated instance.'
        return $false
    } catch {
        Write-Status FAILED ("Elevation failed: {0}" -f $_.Exception.Message)
        return $false
    }
}

function Get-OsInfo {
    try {
        $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
        $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop
        $systemDrive = $os.SystemDrive
        $disk = Get-CimInstance -ClassName Win32_LogicalDisk -Filter ("DeviceID='{0}'" -f $systemDrive) -ErrorAction SilentlyContinue
        $uptime = (Get-Date) - $os.LastBootUpTime

        [pscustomobject]@{
            WindowsVersion = $os.Caption
            Build = $os.BuildNumber
            Version = $os.Version
            Architecture = $os.OSArchitecture
            ComputerName = $env:COMPUTERNAME
            User = [Environment]::UserName
            Edition = $os.Caption
            PowerShell = $PSVersionTable.PSVersion.ToString()
            SystemDrive = $systemDrive
            FreeDiskGB = if ($disk) { [math]::Round($disk.FreeSpace / 1GB,2) } else { $null }
            TotalDiskGB = if ($disk) { [math]::Round($disk.Size / 1GB,2) } else { $null }
            RAMGB = [math]::Round($cs.TotalPhysicalMemory / 1GB,2)
            Uptime = $uptime.ToString('dd\.hh\:mm\:ss')
        }
    } catch {
        Write-Log -Message ("System information collection failed: {0}" -f $_.Exception.Message) -Level WARNING
        return [pscustomobject]@{
            WindowsVersion='Unavailable'; Build='Unavailable'; Version='Unavailable'
            Architecture='Unavailable'; ComputerName=$env:COMPUTERNAME
            User=[Environment]::UserName; Edition='Unavailable'
            PowerShell=$PSVersionTable.PSVersion.ToString(); SystemDrive=$env:SystemDrive
            FreeDiskGB=$null; TotalDiskGB=$null; RAMGB=$null; Uptime='Unavailable'
        }
    }
}

function Show-SystemSummary {
    $info = Get-OsInfo
    Write-Host ("System:            {0}" -f $info.WindowsVersion)
    Write-Host ("Build:             {0}" -f $info.Build)
    Write-Host ("Computer:          {0}" -f $info.ComputerName)
    Write-Host ("User:              {0}" -f $info.User)
    Write-Host ("Administrator:     {0}" -f (Test-AdminPrivileges))
    Write-Host ("PowerShell:        {0}" -f $info.PowerShell)
    Write-Host ("Architecture:      {0}" -f $info.Architecture)
    Write-Host ("System Drive:      {0}" -f $info.SystemDrive)
    Write-Host ("Free Space:        {0} GB" -f $info.FreeDiskGB)
    Write-Host ("RAM:               {0} GB" -f $info.RAMGB)
    Write-Host ("Uptime:            {0}" -f $info.Uptime)
    Write-Host ''
    Write-Log -Message ("System summary: {0} build {1}, {2} GB free, {3} GB RAM." -f $info.WindowsVersion,$info.Build,$info.FreeDiskGB,$info.RAMGB)
}

function Test-CommandAvailable {
    param([Parameter(Mandatory)][string]$Name)
    try { return $null -ne (Get-Command -Name $Name -ErrorAction Stop) } catch { return $false }
}

function Invoke-SafeCommand {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$FilePath,
        [Parameter()][string[]]$Arguments = @(),
        [string]$OperationName = $FilePath
    )

    $start = Get-Date
    Write-Status START $OperationName

    if (-not (Test-CommandAvailable -Name $FilePath)) {
        Write-Status SKIPPED ("Command not available: {0}" -f $FilePath)
        Add-Result -Name $OperationName -Status Skipped -Details 'Command not available.'
        return [pscustomobject]@{ ExitCode = $null; Output = ''; Error = ''; Duration = 0; Skipped = $true }
    }

    $outFile = Join-Path $env:TEMP ("ITSN_{0}_{1}.out" -f ([guid]::NewGuid().ToString('N')), [IO.Path]::GetFileName($FilePath))
    $errFile = Join-Path $env:TEMP ("ITSN_{0}_{1}.err" -f ([guid]::NewGuid().ToString('N')), [IO.Path]::GetFileName($FilePath))

    try {
        $argString = [string]::Join(' ', $Arguments)
        $p = Start-Process -FilePath $FilePath -ArgumentList $argString -Wait -PassThru `
            -RedirectStandardOutput $outFile -RedirectStandardError $errFile -ErrorAction Stop

        $output = if (Test-Path -LiteralPath $outFile) { Get-Content -LiteralPath $outFile -Raw -ErrorAction SilentlyContinue } else { '' }
        $errorText = if (Test-Path -LiteralPath $errFile) { Get-Content -LiteralPath $errFile -Raw -ErrorAction SilentlyContinue } else { '' }
        $duration = ((Get-Date) - $start).TotalSeconds

        if ($output) { Write-Log -Message ("{0} stdout: {1}" -f $OperationName,($output.Trim() -replace "`r?`n",' | ')) }
        if ($errorText) { Write-Log -Message ("{0} stderr: {1}" -f $OperationName,($errorText.Trim() -replace "`r?`n",' | ')) }

        if ($p.ExitCode -eq 0) {
            Write-Status SUCCESS ("{0} completed (exit code 0)." -f $OperationName)
            Add-Result -Name $OperationName -Status Success -Details 'Completed successfully.' -ExitCode $p.ExitCode -DurationSeconds $duration
        } else {
            Write-Status WARNING ("{0} returned exit code {1}." -f $OperationName,$p.ExitCode)
            $detail = $errorText.Trim() -replace "`r?`n",' '
            if (-not $detail) { $detail = $output.Trim() -replace "`r?`n",' ' }
            Add-Result -Name $OperationName -Status Warning -Details $detail -ExitCode $p.ExitCode -DurationSeconds $duration
        }

        return [pscustomobject]@{
            ExitCode = $p.ExitCode
            Output = [string]$output
            Error = [string]$errorText
            Duration = $duration
            Skipped = $false
        }
    } catch {
        $duration = ((Get-Date) - $start).TotalSeconds
        Write-Status FAILED ("{0}: {1}" -f $OperationName,$_.Exception.Message)
        Add-Result -Name $OperationName -Status Failed -Details $_.Exception.Message -ExitCode -1 -DurationSeconds $duration
        return [pscustomobject]@{ ExitCode = -1; Output = ''; Error = $_.Exception.Message; Duration = $duration; Skipped = $false }
    } finally {
        Remove-Item -LiteralPath $outFile,$errFile -Force -ErrorAction SilentlyContinue
    }
}

function Get-PendingRebootState {
    $pending = $false
    $reasons = New-Object System.Collections.ArrayList

    $keys = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending',
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired'
    )
    foreach ($key in $keys) {
        if (Test-Path $key) {
            $pending = $true
            [void]$reasons.Add($key)
        }
    }

    try {
        $sessionManager = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -ErrorAction Stop
        if ($sessionManager.PendingFileRenameOperations) {
            $pending = $true
            [void]$reasons.Add('PendingFileRenameOperations')
        }
    } catch {}

    [pscustomobject]@{ Pending = $pending; Reasons = $reasons }
}

function Get-ImportantServiceStatus {
    $names = @('wuauserv','BITS','CryptSvc','msiserver','RpcSs','Dhcp','Dnscache','NlaSvc','EventLog','WinDefend','MpsSvc')
    $items = foreach ($name in $names) {
        try {
            $s = Get-Service -Name $name -ErrorAction Stop
            [pscustomobject]@{ Name=$name; DisplayName=$s.DisplayName; Status=$s.Status.ToString(); StartType=$s.StartType.ToString() }
        } catch {
            [pscustomobject]@{ Name=$name; DisplayName='Unavailable'; Status='Unavailable'; StartType='Unavailable' }
        }
    }
    return $items
}

function Get-NetworkSnapshot {
    $adapters = @()
    $configs = @()
    try { $adapters = @(Get-NetAdapter -ErrorAction Stop | Where-Object { $_.Status -ne 'Disabled' } | Select-Object Name,InterfaceDescription,Status,LinkSpeed,MacAddress) } catch {}
    try { $configs = @(Get-NetIPConfiguration -ErrorAction Stop | Where-Object { $_.NetAdapter.Status -ne 'Disabled' } | Select-Object InterfaceAlias,IPv4Address,IPv4DefaultGateway,DNSServer) } catch {}
    return [pscustomobject]@{ Adapters=$adapters; Configurations=$configs }
}

function Get-ProblemDevices {
    $devices = @()
    if (Test-CommandAvailable 'Get-PnpDevice') {
        try {
            $devices = @(Get-PnpDevice -PresentOnly -ErrorAction Stop | Where-Object { $_.Status -ne 'OK' } |
                Select-Object FriendlyName,Class,Status,InstanceId,ProblemCode)
        } catch {
            Write-Log -Message ("PnP query failed: {0}" -f $_.Exception.Message) -Level WARNING
        }
    } elseif (Test-CommandAvailable 'Get-CimInstance') {
        try {
            $devices = @(Get-CimInstance Win32_PnPEntity -ErrorAction Stop |
                Where-Object { $_.ConfigManagerErrorCode -and $_.ConfigManagerErrorCode -ne 0 } |
                Select-Object Name,PNPClass,Status,DeviceID,ConfigManagerErrorCode)
        } catch {}
    }
    return $devices
}

function New-SystemRestorePointSafe {
    $script:Session.RestorePointAttempted = $true
    if (-not (Test-CommandAvailable 'Checkpoint-Computer')) {
        Write-Status SKIPPED 'System Restore point creation is not available in this PowerShell environment.'
        Add-Result -Name 'System Restore Point' -Status Skipped -Details 'Checkpoint-Computer unavailable.'
        return $false
    }

    try {
        if (-not (Test-CommandAvailable -Name 'Get-ComputerRestorePoint')) {
            throw 'Get-ComputerRestorePoint is not available.'
        }
        $recent = @(Get-ComputerRestorePoint -ErrorAction SilentlyContinue |
            Where-Object { $_.CreationTime -ge (Get-Date).AddHours(-24) })
        if ($recent.Count -gt 0) {
            Write-Status SKIPPED 'A recent System Restore point already exists; no duplicate was created.'
            Add-Result -Name 'System Restore Point' -Status Skipped -Details 'Recent restore point exists.'
            $script:Session.RestorePointCreated = $true
            return $true
        }

        Write-Status START 'Attempting to create a pre-repair System Restore point.'
        Checkpoint-Computer -Description 'IT Solution Nightmare - Pre Repair' -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
        Write-Status SUCCESS 'System Restore point created.'
        Add-Result -Name 'System Restore Point' -Status Success -Details 'Pre-repair restore point created.'
        $script:Session.RestorePointCreated = $true
        return $true
    } catch {
        Write-Status WARNING ("System Restore point could not be created: {0}" -f $_.Exception.Message)
        Add-Result -Name 'System Restore Point' -Status Warning -Details $_.Exception.Message
        return $false
    }
}

function Remove-SafeTempFiles {
    param([Parameter(Mandatory)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
        Write-Status SKIPPED ("Temporary path does not exist: {0}" -f $Path)
        Add-Result -Name ("Temporary cleanup: {0}" -f $Path) -Status Skipped -Details 'Path unavailable.'
        return
    }

    $name = "Temporary cleanup: $Path"
    $start = Get-Date
    Write-Status START $name
    $removed = 0
    $skipped = 0

    try {
        Get-ChildItem -LiteralPath $Path -File -Force -ErrorAction SilentlyContinue | ForEach-Object {
            try {
                Remove-Item -LiteralPath $_.FullName -Force -ErrorAction Stop
                $removed++
            } catch {
                $skipped++
                Write-Log -Message ("Skipped locked/inaccessible temp file: {0}" -f $_.FullName) -Level WARNING
            }
        }

        $duration = ((Get-Date) - $start).TotalSeconds
        Write-Status SUCCESS ("{0}: removed {1} file(s), skipped {2}." -f $name,$removed,$skipped)
        Add-Result -Name $name -Status Success -Details ("Removed {0}; skipped {1}." -f $removed,$skipped) -DurationSeconds $duration
    } catch {
        Write-Status WARNING ("{0}: {1}" -f $name,$_.Exception.Message)
        Add-Result -Name $name -Status Warning -Details $_.Exception.Message -DurationSeconds (((Get-Date)-$start).TotalSeconds)
    }
}

function Invoke-TempCleanup {
    Remove-SafeTempFiles -Path $env:TEMP
    Remove-SafeTempFiles -Path (Join-Path $env:WINDIR 'Temp')

    if (Test-CommandAvailable 'cleanmgr.exe') {
        [void](Invoke-SafeCommand -FilePath 'cleanmgr.exe' -Arguments @('/verylowdisk') -OperationName 'Windows Disk Cleanup (very-low-disk profile)')
    } else {
        Write-Status SKIPPED 'cleanmgr.exe is not available on this Windows installation.'
        Add-Result -Name 'Windows Disk Cleanup' -Status Skipped -Details 'cleanmgr.exe unavailable.'
    }
}

function Invoke-DISMCheckHealth {
    $r = Invoke-SafeCommand -FilePath 'dism.exe' -Arguments @('/Online','/Cleanup-Image','/CheckHealth') -OperationName 'DISM CheckHealth'
    if ($r.Skipped) { $script:Session.DismCheckHealth = 'Skipped'; return $r }
    $script:Session.DismCheckHealth = if ($r.ExitCode -eq 0) { 'Completed successfully' } else { "Exit code $($r.ExitCode)" }
    return $r
}

function Invoke-DISMScanHealth {
    $r = Invoke-SafeCommand -FilePath 'dism.exe' -Arguments @('/Online','/Cleanup-Image','/ScanHealth') -OperationName 'DISM ScanHealth'
    if ($r.Skipped) { $script:Session.DismScanHealth = 'Skipped'; return $r }
    $script:Session.DismScanHealth = if ($r.ExitCode -eq 0) { 'Completed successfully' } else { "Exit code $($r.ExitCode)" }
    return $r
}

function Invoke-DISMRepair {
    $r = Invoke-SafeCommand -FilePath 'dism.exe' -Arguments @('/Online','/Cleanup-Image','/RestoreHealth') -OperationName 'DISM RestoreHealth'
    if ($r.Skipped) { $script:Session.DismRestoreHealth = 'Skipped'; return $r }
    $script:Session.DismRestoreHealth = if ($r.ExitCode -eq 0) { 'Repair completed' } else { "Exit code $($r.ExitCode)" }
    if ($r.ExitCode -eq 0) { $script:Session.RestartRequired = $true }
    return $r
}

function Invoke-SystemFileRepair {
    $r = Invoke-SafeCommand -FilePath 'sfc.exe' -Arguments @('/scannow') -OperationName 'System File Checker (SFC)'
    if ($r.Skipped) { $script:Session.SfcResult='Skipped'; return $r }
    if ($r.ExitCode -eq 0) { $script:Session.SfcResult = 'Completed successfully' }
    else { $script:Session.SfcResult = "Exit code $($r.ExitCode)" }
    return $r
}

function Invoke-ComponentStoreMaintenance {
    $check = Invoke-DISMCheckHealth
    $scan = Invoke-DISMScanHealth

    $combined = ($check.Output + "`n" + $scan.Output + "`n" + $check.Error + "`n" + $scan.Error)
    $repairNeeded = $false

    if ($combined -match '(?i)repairable|component store is repairable|corruption') {
        $repairNeeded = $true
    }

    if ($repairNeeded -or $check.ExitCode -ne 0 -or $scan.ExitCode -ne 0) {
        Write-Status RUNNING 'DISM indicates a repair may be appropriate; starting RestoreHealth.'
        [void](Invoke-DISMRepair)
    } else {
        Write-Status SUCCESS 'DISM health checks did not indicate a repair requirement.'
        Add-Result -Name 'DISM repair decision' -Status Success -Details 'RestoreHealth not required based on checks.'
    }
}

function Invoke-DiskDiagnostics {
    $drive = $env:SystemDrive
    if (-not $drive) { $drive = 'C:' }

    if (Test-CommandAvailable 'Get-PhysicalDisk') {
        try {
            $pd = @(Get-PhysicalDisk -ErrorAction Stop | Select-Object FriendlyName,MediaType,HealthStatus,OperationalStatus,Size)
            if ($pd.Count -gt 0) {
                Write-Host ''
                Write-Host 'Physical disk health:' -ForegroundColor Cyan
                $pd | Format-Table -AutoSize | Out-Host
                Write-Log -Message ('Physical disks: ' + (($pd | Out-String).Trim() -replace "`r?`n",' | '))
            }
        } catch {
            Write-Log -Message ("Physical disk query failed: {0}" -f $_.Exception.Message) -Level WARNING
        }
    }

    $r = Invoke-SafeCommand -FilePath 'chkdsk.exe' -Arguments @($drive,'/scan') -OperationName ("Online disk scan {0}" -f $drive)
    if ($r.Skipped) { $script:Session.DiskResult='Skipped'; return $r }

    if (($r.Output + $r.Error) -match '(?i)cannot run|schedule|offline|restart') {
        $script:Session.RestartRequired = $true
    }

    $script:Session.DiskResult = if ($r.ExitCode -eq 0) { 'Online scan completed' } else { "Exit code $($r.ExitCode)" }
    return $r
}

function Confirm-DeepDiskScan {
    param([string]$Drive = $env:SystemDrive)
    if (-not $Drive) { $Drive='C:' }

    Write-Host ''
    Write-Host 'DEEP DISK DIAGNOSTICS WARNING' -ForegroundColor Yellow
    Write-Host 'This operation can take a long time and may require a restart.' -ForegroundColor Yellow
    Write-Host 'It is intended for deeper filesystem/storage troubleshooting.' -ForegroundColor Yellow
    Write-Host 'It does not format or partition the drive.' -ForegroundColor Yellow
    $answer = Read-Host ("Schedule chkdsk {0} /f /r? Type YES to continue" -f $Drive)
    if ($answer -ne 'YES') {
        Write-Status SKIPPED 'Deep CHKDSK was not approved.'
        Add-Result -Name 'Deep CHKDSK' -Status Skipped -Details 'User did not confirm.'
        return
    }

    $r = Invoke-SafeCommand -FilePath 'chkdsk.exe' -Arguments @($Drive,'/f','/r') -OperationName ("Deep CHKDSK {0}" -f $Drive)
    if (($r.Output + $r.Error) -match '(?i)restart|next time') {
        $script:Session.ChkdskScheduled = $true
        $script:Session.RestartRequired = $true
    }
}

function Get-WindowsUpdateServiceNames {
    return @('wuauserv','BITS','CryptSvc')
}

function Get-ServiceSafe {
    param([Parameter(Mandatory)][string]$Name)
    try { return Get-Service -Name $Name -ErrorAction Stop } catch { return $null }
}

function Start-ServiceIfStopped {
    param([Parameter(Mandatory)][string]$Name)
    $service = Get-ServiceSafe -Name $Name
    if (-not $service) {
        Write-Status SKIPPED ("Service not present: {0}" -f $Name)
        Add-Result -Name ("Start service {0}" -f $Name) -Status Skipped -Details 'Service not installed.'
        return $false
    }
    if ($service.Status -eq 'Running') {
        Write-Status SUCCESS ("Service already running: {0}" -f $Name)
        Add-Result -Name ("Start service {0}" -f $Name) -Status Success -Details 'Already running.'
        return $true
    }
    try {
        Start-Service -Name $Name -ErrorAction Stop
        $after = Get-ServiceSafe -Name $Name
        if ($after.Status -eq 'Running') {
            Write-Status SUCCESS ("Service started: {0}" -f $Name)
            Add-Result -Name ("Start service {0}" -f $Name) -Status Success -Details 'Started.'
            return $true
        }
        throw "Service state is $($after.Status)."
    } catch {
        Write-Status WARNING ("Could not start {0}: {1}" -f $Name,$_.Exception.Message)
        Add-Result -Name ("Start service {0}" -f $Name) -Status Warning -Details $_.Exception.Message
        return $false
    }
}

function Invoke-WindowsUpdateRepair {
    Write-Status START 'Diagnosing Windows Update services.'
    $names = Get-WindowsUpdateServiceNames
    $before = foreach ($name in $names) {
        $s = Get-ServiceSafe -Name $name
        if ($s) { [pscustomobject]@{Name=$name;Status=$s.Status.ToString();StartType=$s.StartType.ToString()} }
    }
    $before | Format-Table -AutoSize | Out-Host

    foreach ($name in $names) { [void](Start-ServiceIfStopped -Name $name) }

    $updateLogPath = Join-Path $script:LogPath 'WindowsUpdate-Diagnostics.txt'
    try {
        if (Test-CommandAvailable 'Get-WindowsUpdateLog') {
            Write-Status RUNNING 'Generating Windows Update diagnostic log.'
            Get-WindowsUpdateLog -LogPath $updateLogPath -ErrorAction Stop | Out-Null
            Write-Status SUCCESS ("Windows Update diagnostic log saved: {0}" -f $updateLogPath)
            Add-Result -Name 'Windows Update diagnostic log' -Status Success -Details $updateLogPath
        } else {
            Write-Status SKIPPED 'Get-WindowsUpdateLog is not available in this PowerShell environment.'
            Add-Result -Name 'Windows Update diagnostic log' -Status Skipped -Details 'Cmdlet unavailable.'
        }
    } catch {
        Write-Status WARNING ("Windows Update log generation failed: {0}" -f $_.Exception.Message)
        Add-Result -Name 'Windows Update diagnostic log' -Status Warning -Details $_.Exception.Message
    }

    $repairChoice = Read-Host 'Reset Windows Update cache only if needed? Type R to reset, or Enter to skip'
    if ($repairChoice -eq 'R') {
        Write-Host 'The reset renames cache folders rather than deleting them.' -ForegroundColor Yellow
        $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
        try {
            foreach ($name in $names) {
                $s = Get-ServiceSafe -Name $name
                if ($s -and $s.Status -eq 'Running') {
                    Stop-Service -Name $name -Force -ErrorAction Stop
                }
            }

            $renamed = 0
            $sd = Join-Path $env:WINDIR 'SoftwareDistribution'
            $cat = Join-Path $env:WINDIR 'System32\catroot2'
            if (Test-Path $sd) {
                Rename-Item -LiteralPath $sd -NewName ("SoftwareDistribution.ITSN-{0}" -f $stamp) -ErrorAction Stop
                $renamed++
            }
            if (Test-Path $cat) {
                Rename-Item -LiteralPath $cat -NewName ("catroot2.ITSN-{0}" -f $stamp) -ErrorAction Stop
                $renamed++
            }

            foreach ($name in $names) { [void](Start-ServiceIfStopped -Name $name) }

            Write-Status SUCCESS ("Windows Update cache reset completed by renaming {0} cache folder(s)." -f $renamed)
            Add-Result -Name 'Windows Update cache reset' -Status Success -Details 'Cache folders renamed, not deleted.'
            $script:Session.WindowsUpdateResult = 'Cache reset completed'
        } catch {
            foreach ($name in $names) { [void](Start-ServiceIfStopped -Name $name) }
            Write-Status WARNING ("Windows Update cache reset failed: {0}" -f $_.Exception.Message)
            Add-Result -Name 'Windows Update cache reset' -Status Warning -Details $_.Exception.Message
            $script:Session.WindowsUpdateResult = 'Cache reset warning'
        }
    } else {
        Write-Status SUCCESS 'Windows Update services were checked; cache reset was not requested.'
        Add-Result -Name 'Windows Update repair' -Status Success -Details 'Service diagnostics completed; cache reset skipped.'
        $script:Session.WindowsUpdateResult = 'Service diagnostics completed'
    }

    $after = foreach ($name in $names) {
        $s = Get-ServiceSafe -Name $name
        if ($s) { [pscustomobject]@{Name=$name;Status=$s.Status.ToString();StartType=$s.StartType.ToString()} }
    }
    $after | Format-Table -AutoSize | Out-Host
}

function Test-Connectivity {
    $results = New-Object System.Collections.ArrayList

    try {
        $ok = Test-Connection -ComputerName '127.0.0.1' -Count 1 -Quiet -ErrorAction SilentlyContinue
        [void]$results.Add([pscustomobject]@{Target='127.0.0.1';Test='Loopback';Success=$ok})
    } catch {
        [void]$results.Add([pscustomobject]@{Target='127.0.0.1';Test='Loopback';Success=$false})
    }

    $snapshot = Get-NetworkSnapshot
    $gateway = $null
    foreach ($cfg in $snapshot.Configurations) {
        if ($cfg.IPv4DefaultGateway) { $gateway = @($cfg.IPv4DefaultGateway)[0].NextHop; break }
    }

    if ($gateway) {
        try {
            $ok = Test-Connection -ComputerName $gateway -Count 1 -Quiet -ErrorAction SilentlyContinue
            [void]$results.Add([pscustomobject]@{Target=$gateway;Test='Default gateway';Success=$ok})
        } catch {
            [void]$results.Add([pscustomobject]@{Target=$gateway;Test='Default gateway';Success=$false})
        }
    } else {
        [void]$results.Add([pscustomobject]@{Target='N/A';Test='Default gateway';Success=$false})
    }

    if (Test-CommandAvailable 'Resolve-DnsName') {
        try {
            Resolve-DnsName -Name 'www.microsoft.com' -Type A -ErrorAction Stop | Out-Null
            [void]$results.Add([pscustomobject]@{Target='www.microsoft.com';Test='DNS resolution';Success=$true})
        } catch {
            [void]$results.Add([pscustomobject]@{Target='www.microsoft.com';Test='DNS resolution';Success=$false})
        }
    } else {
        $dnsResult = Invoke-SafeCommand -FilePath 'nslookup.exe' -Arguments @('www.microsoft.com') -OperationName 'DNS resolution test'
        [void]$results.Add([pscustomobject]@{Target='www.microsoft.com';Test='DNS resolution';Success=($dnsResult.ExitCode -eq 0)})
    }

    try {
        $internet = Test-NetConnection -ComputerName 'www.microsoft.com' -Port 443 -InformationLevel Quiet -ErrorAction Stop
        [void]$results.Add([pscustomobject]@{Target='www.microsoft.com:443';Test='Internet HTTPS';Success=$internet})
    } catch {
        try {
            $r = Invoke-SafeCommand -FilePath 'ping.exe' -Arguments @('www.microsoft.com','-n','1') -OperationName 'Internet connectivity test'
            [void]$results.Add([pscustomobject]@{Target='www.microsoft.com';Test='Internet connectivity';Success=($r.ExitCode -eq 0)})
        } catch {
            [void]$results.Add([pscustomobject]@{Target='www.microsoft.com';Test='Internet connectivity';Success=$false})
        }
    }

    return $results
}

function Invoke-NetworkRepair {
    Write-Status START 'Collecting network configuration.'
    $snapshot = Get-NetworkSnapshot
    if ($snapshot.Adapters.Count -gt 0) { $snapshot.Adapters | Format-Table -AutoSize | Out-Host }
    if ($snapshot.Configurations.Count -gt 0) { $snapshot.Configurations | Format-List | Out-Host }

    Write-Status START 'Testing current network connectivity.'
    $before = @(Test-Connectivity)
    $before | Format-Table -AutoSize | Out-Host

    $internetHealthy = @($before | Where-Object { $_.Test -eq 'Internet HTTPS' -and $_.Success }).Count -gt 0
    $dnsHealthy = @($before | Where-Object { $_.Test -eq 'DNS resolution' -and $_.Success }).Count -gt 0

    if ($internetHealthy -and $dnsHealthy) {
        Write-Status SUCCESS 'Network connectivity and DNS are currently healthy; no reset is required.'
        Add-Result -Name 'Network repair decision' -Status Success -Details 'No reset needed.'
        $script:Session.NetworkResult = 'Healthy; no reset performed'
        return
    }

    $confirm = Read-Host 'Network tests show an issue. Apply DNS/Winsock/TCP-IP repair? Type Y to continue'
    if ($confirm -ne 'Y') {
        Write-Status SKIPPED 'Network stack repair was not approved.'
        Add-Result -Name 'Network stack repair' -Status Skipped -Details 'User did not confirm.'
        $script:Session.NetworkResult = 'Diagnostics only'
        return
    }

    [void](Invoke-SafeCommand -FilePath 'ipconfig.exe' -Arguments @('/flushdns') -OperationName 'Flush DNS resolver cache')
    [void](Invoke-SafeCommand -FilePath 'netsh.exe' -Arguments @('winsock','reset') -OperationName 'Reset Winsock catalog')
    [void](Invoke-SafeCommand -FilePath 'netsh.exe' -Arguments @('int','ip','reset') -OperationName 'Reset TCP/IP stack')
    $script:Session.RestartRequired = $true

    Write-Status START 'Retesting network after repair commands.'
    $after = @(Test-Connectivity)
    $after | Format-Table -AutoSize | Out-Host
    $successful = @($after | Where-Object { $_.Success }).Count
    if ($successful -ge 2) {
        Write-Status SUCCESS 'Network repair completed with positive connectivity checks.'
        Add-Result -Name 'Network repair result' -Status Success -Details 'Post-repair tests produced successful checks.'
        $script:Session.NetworkResult = 'Repair completed'
    } else {
        Write-Status WARNING 'Network repair commands completed, but post-repair connectivity is still impaired.'
        Add-Result -Name 'Network repair result' -Status Warning -Details 'Connectivity remains impaired.'
        $script:Session.NetworkResult = 'Repair completed; connectivity still impaired'
    }
}

function Invoke-ExplorerRepair {
    Write-Status START 'Checking Windows Explorer.'
    $explorer = @(Get-Process -Name explorer -ErrorAction SilentlyContinue)
    if ($explorer.Count -eq 0) {
        Write-Status WARNING 'Explorer is not currently running. Starting explorer.exe.'
        try {
            Start-Process -FilePath (Join-Path $env:WINDIR 'explorer.exe') -ErrorAction Stop
            Write-Status SUCCESS 'Explorer started.'
            Add-Result -Name 'Explorer repair' -Status Success -Details 'Explorer was not running and was started.'
        } catch {
            Write-Status FAILED ("Could not start Explorer: {0}" -f $_.Exception.Message)
            Add-Result -Name 'Explorer repair' -Status Failed -Details $_.Exception.Message
        }
        return
    }

    $confirm = Read-Host 'Restart Windows Explorer? This closes and reopens Explorer windows. Type Y to continue'
    if ($confirm -ne 'Y') {
        Write-Status SKIPPED 'Explorer restart was not approved.'
        Add-Result -Name 'Explorer restart' -Status Skipped -Details 'User did not confirm.'
        return
    }

    try {
        Stop-Process -Name explorer -ErrorAction Stop
        Start-Sleep -Seconds 1
        Start-Process -FilePath (Join-Path $env:WINDIR 'explorer.exe') -ErrorAction Stop
        Write-Status SUCCESS 'Windows Explorer restarted.'
        Add-Result -Name 'Explorer restart' -Status Success -Details 'Explorer restarted normally.'
    } catch {
        Write-Status FAILED ("Explorer restart failed: {0}" -f $_.Exception.Message)
        Add-Result -Name 'Explorer restart' -Status Failed -Details $_.Exception.Message
    }
}

function Invoke-ServiceRepair {
    Write-Status START 'Checking important Windows services.'
    $items = Get-ImportantServiceStatus
    $items | Format-Table -AutoSize | Out-Host

    $safeStart = @('wuauserv','BITS','CryptSvc','Dhcp','Dnscache','NlaSvc','EventLog')
    foreach ($name in $safeStart) { [void](Start-ServiceIfStopped -Name $name) }

    foreach ($name in @('WinDefend','MpsSvc')) {
        $s = Get-ServiceSafe -Name $name
        if ($s -and $s.Status -eq 'Stopped') {
            Write-Status WARNING ("Security service is stopped and was not forcibly changed: {0}" -f $name)
            Add-Result -Name ("Security service {0}" -f $name) -Status Warning -Details 'Stopped; no startup-type change or forced repair was performed.'
        }
    }

    $after = Get-ImportantServiceStatus
    $after | Format-Table -AutoSize | Out-Host
}

function Get-StartupDiagnostics {
    Write-Status START 'Collecting startup and performance information.'

    $startup = @()
    if (Test-CommandAvailable 'Get-CimInstance') {
        try {
            $startup = @(Get-CimInstance Win32_StartupCommand -ErrorAction Stop |
                Select-Object Name,Command,Location,User)
        } catch {}
    }

    if ($startup.Count -gt 0) {
        Write-Host 'Startup entries:' -ForegroundColor Cyan
        $startup | Format-Table -Wrap -AutoSize | Out-Host
        Write-Log -Message ('Startup entries: ' + (($startup | Out-String).Trim() -replace "`r?`n",' | '))
    } else {
        Write-Host 'Startup entries: none returned by the available CIM provider.' -ForegroundColor DarkGray
    }

    try {
        $cpu = Get-CimInstance Win32_Processor -ErrorAction Stop | Measure-Object -Property LoadPercentage -Average
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
        $usedMem = (($os.TotalVisibleMemorySize - $os.FreePhysicalMemory) * 1KB)
        $totalMem = $os.TotalVisibleMemorySize * 1KB
        Write-Host ("Average CPU load: {0}%" -f [math]::Round($cpu.Average,1))
        Write-Host ("Memory used:       {0}%" -f [math]::Round(($usedMem / $totalMem) * 100,1))
        Add-Result -Name 'Startup/performance diagnostics' -Status Success -Details 'Collected startup, CPU and memory information.'
    } catch {
        Write-Status WARNING ("Performance query failed: {0}" -f $_.Exception.Message)
        Add-Result -Name 'Startup/performance diagnostics' -Status Warning -Details $_.Exception.Message
    }

    try {
        $top = @(Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 10 Id,ProcessName,CPU,WorkingSet64)
        Write-Host 'Top processes by memory:' -ForegroundColor Cyan
        $top | Select-Object Id,ProcessName,CPU,@{N='WorkingSetMB';E={[math]::Round($_.WorkingSet64/1MB,1)}} | Format-Table -AutoSize | Out-Host
    } catch {}

    Write-Host ''
    Write-Host 'No startup applications or services were disabled automatically.' -ForegroundColor Yellow
}

function Get-PerformanceSnapshot {
    $snapshot = [ordered]@{}
    try {
        $cpu = Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average
        $snapshot.CPUPercent = [math]::Round($cpu.Average,1)
    } catch { $snapshot.CPUPercent = $null }
    try {
        $os = Get-CimInstance Win32_OperatingSystem
        $snapshot.MemoryUsedPercent = [math]::Round((($os.TotalVisibleMemorySize-$os.FreePhysicalMemory)/$os.TotalVisibleMemorySize)*100,1)
    } catch { $snapshot.MemoryUsedPercent = $null }
    try {
        $disk = Get-CimInstance Win32_LogicalDisk -Filter ("DeviceID='{0}'" -f $env:SystemDrive)
        $snapshot.SystemDriveFreeGB = [math]::Round($disk.FreeSpace/1GB,2)
    } catch { $snapshot.SystemDriveFreeGB = $null }
    return [pscustomobject]$snapshot
}

function Invoke-DeviceDiagnostics {
    Write-Status START 'Checking Plug and Play devices for reported problems.'
    $devices = @(Get-ProblemDevices)
    if ($devices.Count -eq 0) {
        Write-Status SUCCESS 'No present Plug and Play devices reported a non-OK status.'
        Add-Result -Name 'Problem device diagnostics' -Status Success -Details 'No problem devices found.'
        $script:Session.DeviceResult = 'No problem devices found'
        return
    }

    Write-Host ''
    $devices | Format-Table -AutoSize | Out-Host
    Write-Status WARNING ("Detected {0} device(s) with a non-OK status." -f $devices.Count)
    Add-Result -Name 'Problem device diagnostics' -Status Warning -Details ("Detected {0} non-OK device(s)." -f $devices.Count)
    $script:Session.DeviceResult = "$($devices.Count) problem device(s)"
}

function Invoke-GraphicsKnowledgeHelp {
    Write-Host ''
    Write-Host 'Display / graphics troubleshooting:' -ForegroundColor Cyan
    Write-Host '  Win + Ctrl + Shift + B  - reset the Windows graphics driver'
    Write-Host '  Ctrl + Shift + Esc       - open Task Manager'
    Write-Host ''
    Write-Host 'The graphics reset shortcut is not executed automatically by this tool.'
    Write-Host 'Use Restart Explorer for Explorer/Desktop symptoms.'
    Write-Host ''
}

function Show-TroubleshootingHelp {
    Write-ITSNHeader
    Write-Host 'Windows troubleshooting quick reference' -ForegroundColor Cyan
    Write-Host ''
    Write-Host 'Win + Ctrl + Shift + B  - Screen/graphics driver reset'
    Write-Host 'Ctrl + Shift + Esc       - Task Manager'
    Write-Host 'Win + R                  - Run dialog'
    Write-Host '%TEMP% / TEMP           - Temporary-file locations'
    Write-Host 'cleanmgr                 - Windows Disk Cleanup'
    Write-Host 'msconfig                 - System Configuration'
    Write-Host 'powercfg.cpl             - Power Options'
    Write-Host 'sfc /scannow             - System File Checker'
    Write-Host 'DISM /Online /Cleanup-Image /RestoreHealth - component repair'
    Write-Host 'chkdsk C: /scan          - online disk scan'
    Write-Host 'chkdsk C: /f /r          - deep filesystem/bad-sector check; may require restart'
    Write-Host 'shutdown /r /t 0         - normal restart request'
    Write-Host ''
    Write-Host 'Commands can have side effects. Use the tool modules and confirmations where possible.' -ForegroundColor Yellow
    Read-Host 'Press Enter to return'
}

function Get-HealthSnapshot {
    $info = Get-OsInfo
    $pending = Get-PendingRebootState
    $services = @(Get-ImportantServiceStatus)
    $network = Get-NetworkSnapshot
    $devices = @(Get-ProblemDevices)
    $performance = Get-PerformanceSnapshot
    $disks = @()
    if (Test-CommandAvailable 'Get-PhysicalDisk') {
        try { $disks = @(Get-PhysicalDisk | Select-Object FriendlyName,MediaType,HealthStatus,OperationalStatus,@{N='SizeGB';E={[math]::Round($_.Size/1GB,1)}}) } catch {}
    }

    return [pscustomobject]@{
        System = $info
        PendingReboot = $pending
        Services = $services
        Network = $network
        ProblemDevices = $devices
        Performance = $performance
        PhysicalDisks = $disks
    }
}

function New-SystemReport {
    Initialize-Environment
    $stamp = Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'
    $path = Join-Path $script:ReportPath ("ITSolutionNightmare_Report_{0}.txt" -f $stamp)
    $health = Get-HealthSnapshot
    $summary = @($script:Results | Group-Object Status | ForEach-Object { [pscustomobject]@{Status=$_.Name;Count=$_.Count} })

    try {
        $lines = New-Object System.Collections.Generic.List[string]
        $lines.Add($script:AppName)
        $lines.Add("by $($script:Creator)")
        $lines.Add($script:Copyright)
        $lines.Add("Version: $($script:AppVersion)")
        $lines.Add("Generated: $(Get-Date -Format 's')")
        $lines.Add('')
        $lines.Add('SYSTEM')
        $lines.Add("Windows: $($health.System.WindowsVersion)")
        $lines.Add("Build: $($health.System.Build)")
        $lines.Add("Architecture: $($health.System.Architecture)")
        $lines.Add("Computer: $($health.System.ComputerName)")
        $lines.Add("User: $($health.System.User)")
        $lines.Add("PowerShell: $($health.System.PowerShell)")
        $lines.Add("System Drive: $($health.System.SystemDrive)")
        $lines.Add("Free Space GB: $($health.System.FreeDiskGB)")
        $lines.Add("RAM GB: $($health.System.RAMGB)")
        $lines.Add("Uptime: $($health.System.Uptime)")
        $lines.Add("Pending Reboot: $($health.PendingReboot.Pending)")
        $lines.Add("Pending Reboot Reasons: $([string]::Join('; ', $health.PendingReboot.Reasons))")
        $lines.Add('')
        $lines.Add('HARDWARE / DISK')
        if ($health.PhysicalDisks.Count -gt 0) {
            foreach ($d in $health.PhysicalDisks) {
                $lines.Add(("{0} | {1} | Health={2} | Operational={3} | {4} GB" -f $d.FriendlyName,$d.MediaType,$d.HealthStatus,$d.OperationalStatus,$d.SizeGB))
            }
        } else { $lines.Add('Physical disk health cmdlet unavailable or no data returned.') }
        $lines.Add('')
        $lines.Add('WINDOWS / REPAIR RESULTS')
        $lines.Add("DISM CheckHealth: $($script:Session.DismCheckHealth)")
        $lines.Add("DISM ScanHealth: $($script:Session.DismScanHealth)")
        $lines.Add("DISM RestoreHealth: $($script:Session.DismRestoreHealth)")
        $lines.Add("SFC: $($script:Session.SfcResult)")
        $lines.Add("Windows Update: $($script:Session.WindowsUpdateResult)")
        $lines.Add("Disk: $($script:Session.DiskResult)")
        $lines.Add('')
        $lines.Add('NETWORK')
        foreach ($a in $health.Network.Adapters) {
            $lines.Add(("Adapter: {0} | {1} | Status={2} | Link={3}" -f $a.Name,$a.InterfaceDescription,$a.Status,$a.LinkSpeed))
        }
        foreach ($c in $health.Network.Configurations) {
            $lines.Add(("IP config: {0} | IPv4={1} | Gateway={2} | DNS={3}" -f $c.InterfaceAlias,($c.IPv4Address -join ','),($c.IPv4DefaultGateway -join ','),($c.DNSServer -join ',')))
        }
        $lines.Add('')
        $lines.Add('DEVICES')
        if ($health.ProblemDevices.Count -gt 0) {
            foreach ($d in $health.ProblemDevices) {
                $lines.Add(("Problem: {0} | Class={1} | Status={2} | Code={3}" -f $d.FriendlyName,$d.Class,$d.Status,$d.ProblemCode))
            }
        } else { $lines.Add('No present problem devices reported.') }
        $lines.Add('')
        $lines.Add('SERVICES')
        foreach ($s in $health.Services) {
            $lines.Add(("{0} | {1} | StartType={2}" -f $s.Name,$s.Status,$s.StartType))
        }
        $lines.Add('')
        $lines.Add('PERFORMANCE')
        $lines.Add("CPU %: $($health.Performance.CPUPercent)")
        $lines.Add("Memory %: $($health.Performance.MemoryUsedPercent)")
        $lines.Add("System drive free GB: $($health.Performance.SystemDriveFreeGB)")
        $lines.Add('')
        $lines.Add('REPAIR SUMMARY')
        foreach ($row in $summary) { $lines.Add(("{0}: {1}" -f $row.Status,$row.Count)) }
        $lines.Add('')
        $lines.Add('DETAILED OPERATIONS')
        foreach ($r in $script:Results) {
            $lines.Add(("{0} | {1} | Exit={2} | {3} | {4}s" -f $r.Status,$r.Name,$r.ExitCode,$r.Details,$r.DurationSeconds))
        }
        $lines.Add('')
        $lines.Add('SAFETY BOUNDARY')
        $lines.Add('The tool does not intentionally delete or modify personal user data.')
        $lines.Add('No software can guarantee data safety when the underlying storage device or filesystem is physically failing.')
        $lines.Add('The tool does not modify EFI/BCD/boot partitions, format drives, reinstall Windows, disable security protections, or collect credentials.')
        [IO.File]::WriteAllLines($path,$lines,[Text.Encoding]::UTF8)
        Write-Status SUCCESS ("System health report saved: {0}" -f $path)
        Add-Result -Name 'System health report' -Status Success -Details $path
        return $path
    } catch {
        Write-Status FAILED ("Could not create system report: {0}" -f $_.Exception.Message)
        Add-Result -Name 'System health report' -Status Failed -Details $_.Exception.Message
        return $null
    }
}

function Show-RepairSummary {
    Write-Host ''
    Write-Host ('=' * 60) -ForegroundColor DarkCyan
    Write-Host 'REPAIR COMPLETED' -ForegroundColor Cyan
    Write-Host ('=' * 60) -ForegroundColor DarkCyan
    $success = @($script:Results | Where-Object Status -eq 'Success').Count
    $warning = @($script:Results | Where-Object Status -eq 'Warning').Count
    $failed = @($script:Results | Where-Object Status -eq 'Failed').Count
    $skipped = @($script:Results | Where-Object Status -eq 'Skipped').Count
    Write-Host ("Successful: {0}" -f $success) -ForegroundColor Green
    Write-Host ("Warnings:   {0}" -f $warning) -ForegroundColor Yellow
    Write-Host ("Failed:     {0}" -f $failed) -ForegroundColor Red
    Write-Host ("Skipped:    {0}" -f $skipped) -ForegroundColor DarkYellow
    Write-Host ("Log:        {0}" -f $script:CurrentLog)
    Write-Host ''
    Write-Log -Message ("Summary: Successful={0}; Warnings={1}; Failed={2}; Skipped={3}" -f $success,$warning,$failed,$skipped)
}

function Confirm-SafeRestart {
    if (-not $script:Session.RestartRequired) {
        Write-Status SUCCESS 'No restart was requested by the repair modules.'
        return $false
    }

    Write-Host ''
    Write-Host ('=' * 60) -ForegroundColor Yellow
    Write-Host 'RESTART RECOMMENDED' -ForegroundColor Yellow
    Write-Host ('=' * 60) -ForegroundColor Yellow
    Write-Host 'Some repairs may not take effect until Windows restarts.' -ForegroundColor Yellow
    Write-Host 'Save all open work before restarting.' -ForegroundColor Yellow
    Write-Host 'A normal Windows restart will be requested; applications may prompt to save.' -ForegroundColor Yellow
    Write-Host ''

    $answer = Read-Host 'Restart now? Type Y to start a 30-second countdown, or N to cancel'
    if ($answer -ne 'Y') {
        Write-Status SKIPPED 'Automatic restart cancelled by the user.'
        Add-Result -Name 'Automatic restart' -Status Skipped -Details 'User cancelled.'
        return $false
    }

    Write-Host ''
    Write-Host '============================================================' -ForegroundColor Yellow
    Write-Host 'REPAIR COMPLETED' -ForegroundColor Cyan
    Write-Host '============================================================' -ForegroundColor Yellow
    Write-Host 'The computer will restart in 30 seconds.' -ForegroundColor Yellow
    Write-Host 'Please save all open work.' -ForegroundColor Yellow
    Write-Host 'Press C in this console to cancel the automatic restart.' -ForegroundColor Yellow
    Write-Host ''

    for ($i = 30; $i -ge 1; $i--) {
        Write-Host ("Restarting in {0} seconds... " -f $i) -NoNewline
        $keyPressed = $false
        try {
            if ([Console]::KeyAvailable) {
                $key = [Console]::ReadKey($true)
                if ($key.Key -eq 'C') { $keyPressed = $true }
            }
        } catch {}
        if ($keyPressed) {
            Write-Host ''
            Write-Status SKIPPED 'Automatic restart cancelled.'
            Add-Result -Name 'Automatic restart' -Status Skipped -Details 'User pressed C.'
            return $false
        }
        Start-Sleep -Seconds 1
        Write-Host "`r" -NoNewline
    }
    Write-Host ''

    try {
        $result = Invoke-SafeCommand -FilePath 'shutdown.exe' -Arguments @('/r','/t','0') -OperationName 'Normal Windows restart'
        if ($result.ExitCode -eq 0) {
            $script:Session.RestartScheduledByTool = $true
            Add-Result -Name 'Automatic restart' -Status Success -Details 'Normal restart requested.'
            return $true
        }
        throw "shutdown.exe returned exit code $($result.ExitCode)."
    } catch {
        Write-Status FAILED ("Restart request failed: {0}" -f $_.Exception.Message)
        Add-Result -Name 'Automatic restart' -Status Failed -Details $_.Exception.Message
        return $false
    }
}

function Invoke-FullShutdown {
    Write-Host 'A normal shutdown lets applications close normally and does not use /f.' -ForegroundColor Yellow
    $answer = Read-Host 'Shutdown the computer? Type YES to continue'
    if ($answer -ne 'YES') {
        Write-Status SKIPPED 'Full shutdown cancelled.'
        return
    }
    [void](Invoke-SafeCommand -FilePath 'shutdown.exe' -Arguments @('/s','/t','0') -OperationName 'Normal Windows shutdown')
}

function Invoke-QuickFix {
    Write-Status START 'Quick Fix: safe, targeted repair sequence.'
    [void](New-SystemRestorePointSafe)
    Invoke-TempCleanup
    Invoke-SystemFileRepair
    Invoke-ExplorerRepair
    Write-Status SUCCESS 'Quick Fix sequence completed.'
}

function Invoke-WindowsRepair {
    Write-Status START 'Windows Repair sequence.'
    [void](New-SystemRestorePointSafe)
    Invoke-ComponentStoreMaintenance
    Invoke-SystemFileRepair
    Invoke-ServiceRepair
    Write-Status SUCCESS 'Windows Repair sequence completed.'
}

function Invoke-FullRepair {
    Write-Status START 'One-Click Full Repair started.'
    Show-SystemSummary

    Write-Host ''
    Write-Host 'Safety: the full workflow is limited to the currently running Windows installation.' -ForegroundColor Yellow
    Write-Host 'No EFI/BCD/boot/partition/format/reset/reinstall operations are performed.' -ForegroundColor Yellow
    Write-Host ''

    [void](New-SystemRestorePointSafe)
    Invoke-TempCleanup
    Invoke-ComponentStoreMaintenance
    Invoke-SystemFileRepair
    Invoke-DiskDiagnostics
    Invoke-WindowsUpdateRepair
    Invoke-NetworkRepair
    Invoke-ServiceRepair
    Invoke-DeviceDiagnostics
    Get-StartupDiagnostics

    $report = New-SystemReport
    # Full Repair always offers the requested normal restart countdown.
    $script:Session.RestartRequired = $true
    Show-RepairSummary

    if ($report) { Write-Host ("Report: {0}" -f $report) -ForegroundColor Cyan }

    [void](Confirm-SafeRestart)
}

function Invoke-AdvancedDiagnostics {
    while ($true) {
        Write-ITSNHeader -Clear
        Write-Host 'ADVANCED DIAGNOSTICS' -ForegroundColor Cyan
        Write-Host ''
        Write-Host '[1] Deep CHKDSK (/f /r) - confirmation required'
        Write-Host '[2] DISM ScanHealth'
        Write-Host '[3] Physical disk health'
        Write-Host '[4] Problem devices'
        Write-Host '[5] Startup / performance'
        Write-Host '[6] Windows services'
        Write-Host '[7] Graphics / Explorer help'
        Write-Host '[8] Full shutdown'
        Write-Host '[0] Back'
        Write-Host ''
        $choice = Read-Host 'Select'
        switch ($choice) {
            '1' { Confirm-DeepDiskScan }
            '2' { [void](Invoke-DISMScanHealth) }
            '3' {
                if (Test-CommandAvailable 'Get-PhysicalDisk') {
                    try { Get-PhysicalDisk | Format-Table FriendlyName,MediaType,HealthStatus,OperationalStatus,@{N='SizeGB';E={[math]::Round($_.Size/1GB,1)}} -AutoSize | Out-Host }
                    catch { Write-Status WARNING $_.Exception.Message }
                } else { Write-Status SKIPPED 'Get-PhysicalDisk is unavailable.' }
            }
            '4' { Invoke-DeviceDiagnostics }
            '5' { Get-StartupDiagnostics }
            '6' { Invoke-ServiceRepair }
            '7' { Invoke-GraphicsKnowledgeHelp }
            '8' { Invoke-FullShutdown }
            '0' { return }
            default { Write-Status WARNING 'Invalid selection.' }
        }
        Read-Host 'Press Enter to continue' | Out-Null
    }
}

function Show-LastLog {
    if (-not (Test-Path -LiteralPath $script:LogPath)) {
        Write-Status WARNING 'Log directory does not exist.'
        return
    }
    $latest = Get-ChildItem -LiteralPath $script:LogPath -Filter '*.log' -File -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $latest) {
        Write-Status WARNING 'No repair logs exist yet.'
        return
    }
    Write-Host ''
    Write-Host ("Latest log: {0}" -f $latest.FullName) -ForegroundColor Cyan
    Write-Host ''
    Get-Content -LiteralPath $latest.FullName -Tail 120 | Out-Host
}

function Invoke-SystemHealthReportOnly {
    $report = New-SystemReport
    if ($report) {
        Write-Host ''
        Write-Host ("Report saved to: {0}" -f $report) -ForegroundColor Cyan
    }
}

function Show-MainMenu {
    while ($true) {
        Write-ITSNHeader -Clear
        Show-SystemSummary
        Write-Host ('-' * 60) -ForegroundColor DarkGray
        Write-Host '[1] ONE-CLICK FULL REPAIR'
        Write-Host '[2] QUICK FIX'
        Write-Host '[3] WINDOWS REPAIR'
        Write-Host '[4] NETWORK REPAIR'
        Write-Host '[5] DISK DIAGNOSTICS'
        Write-Host '[6] WINDOWS UPDATE'
        Write-Host '[7] SYSTEM HEALTH'
        Write-Host '[8] ADVANCED TOOLS'
        Write-Host '[9] VIEW LOG'
        Write-Host '[H] HELP'
        Write-Host '[F] FULL AUTOMATIC REPAIR'
        Write-Host '[0] EXIT'
        Write-Host ''
        $choice = Read-Host 'Select an option'

        switch ($choice.ToUpperInvariant()) {
            '1' { Invoke-FullRepair; return }
            '2' { Invoke-QuickFix; Show-RepairSummary; Read-Host 'Press Enter to return' | Out-Null }
            '3' { Invoke-WindowsRepair; Show-RepairSummary; Read-Host 'Press Enter to return' | Out-Null }
            '4' { Invoke-NetworkRepair; Show-RepairSummary; Read-Host 'Press Enter to return' | Out-Null }
            '5' { Invoke-DiskDiagnostics; Show-RepairSummary; Read-Host 'Press Enter to return' | Out-Null }
            '6' { Invoke-WindowsUpdateRepair; Show-RepairSummary; Read-Host 'Press Enter to return' | Out-Null }
            '7' { Invoke-SystemHealthReportOnly; Read-Host 'Press Enter to return' | Out-Null }
            '8' { Invoke-AdvancedDiagnostics }
            '9' { Show-LastLog; Read-Host 'Press Enter to return' | Out-Null }
            'H' { Show-TroubleshootingHelp }
            'F' { Invoke-FullRepair; return }
            '0' {
                Write-Status SUCCESS 'Exiting IT Solution Nightmare.'
                return
            }
            default {
                Write-Status WARNING 'Invalid selection.'
                Start-Sleep -Milliseconds 800
            }
        }
    }
}

function Write-SafetyNotice {
    Write-Host ''
    Write-Host 'SAFETY NOTICE' -ForegroundColor Yellow
    Write-Host 'The tool does not intentionally delete or modify personal user data.' -ForegroundColor Yellow
    Write-Host 'However, no software can guarantee data safety when the underlying storage device' -ForegroundColor Yellow
    Write-Host 'or filesystem is physically failing.' -ForegroundColor Yellow
    Write-Host ''
    Write-Host 'This tool does not intentionally:' -ForegroundColor Yellow
    Write-Host '  - format or partition drives'
    Write-Host '  - run diskpart, bootrec or bcdedit automatically'
    Write-Host '  - modify EFI, BCD, Recovery/WinRE or installation media'
    Write-Host '  - reinstall/reset Windows'
    Write-Host '  - disable Defender, Firewall, UAC or Windows Update'
    Write-Host '  - uninstall applications or delete drivers'
    Write-Host '  - collect passwords, cookies, tokens or private keys'
    Write-Host ''
}

function Initialize-Session {
    Initialize-Environment
    New-RepairLog
    Write-SafetyNotice
}

try {
    if (-not (Restart-AsAdministrator)) {
        if (-not (Test-AdminPrivileges)) { exit 1 }
    }

    Initialize-Session
    Write-ITSNHeader -Clear
    Show-SystemSummary
    Write-Host ("Version: {0}" -f $script:AppVersion) -ForegroundColor DarkGray
    Write-Host ("Log: {0}" -f $script:CurrentLog) -ForegroundColor DarkGray
    Write-Host ''

    Show-MainMenu
}
catch {
    Write-Status FAILED ("Unhandled top-level error: {0}" -f $_.Exception.Message)
    Write-Log -Message ("Unhandled top-level error: {0}`n{1}" -f $_.Exception.Message,$_.ScriptStackTrace) -Level FAILED
    try { Show-RepairSummary } catch {}
    exit 1
}
finally {
    Write-Log -Message ("Session ended: {0}" -f (Get-Date -Format 's'))
}
