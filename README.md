<div align="center">
  <img src="./Banner.jpeg" alt="IT-Solution-Nightmare-v2.0 PowerShell Banner" width="100%" style="max-width: 850px; border-radius: 8px;" />
  <br />
</div>
## 🚀 Run IT Solution Nightmare Version 2.0 🚀

**One-command Windows troubleshooting and repair tool.**

### Quick Launch

Open Windows PowerShell, copy the command below, paste it and press Enter.

```powershell
irm 'https://raw.githubusercontent.com/sudoriazhussain/IT-Solution-Nightmare-v2.0/main/Launch-IT-Solution-Nightmare.ps1' | iex
```

### How it works

1. Downloads the official launcher from GitHub.
2. Downloads and verifies the main PowerShell application.
3. Requests Administrator permission.
4. Launches IT Solution Nightmare.

**Created by:** Riaz Hussain x Snowleopard Pakistan

**Copyright © 2026 Riaz Hussain x Snowleopard Pakistan.**

**Security notice:** Review the publicly available source code before execution.

## 1. Architecture

The project is a single-file, modular PowerShell helpdesk utility:

- startup/elevation layer
- system inventory
- structured status/logging engine
- safe command execution wrapper
- restore-point attempt
- temporary-file cleanup
- DISM component-store diagnostics/repair
- SFC
- online CHKDSK diagnostics
- optional deep CHKDSK under Advanced Diagnostics
- Windows Update service/cache diagnostics
- network diagnostics and conditional Winsock/TCP-IP repair
- Explorer repair
- safe Windows-service checks
- startup/performance diagnostics
- PnP problem-device diagnostics
- health report generation
- interactive menu
- safe normal restart countdown

The architecture is original. The requested third-party projects were treated only as high-level usability/architecture inspiration; no source code is copied.

## 2. Complete PowerShell source

See `IT-Solution-Nightmare.ps1`.

The script is intentionally self-contained and uses built-in Windows/PowerShell functionality.

## 3. Optional CMD launcher

`Run-IT-Solution-Nightmare.cmd` launches the local PowerShell script with Windows PowerShell 5.1.

The PowerShell script itself handles UAC elevation.

## 4. Folder structure

```text
IT-Solution-Nightmare/
├── IT-Solution-Nightmare.ps1
├── Run-IT-Solution-Nightmare.cmd
└── README.md
```

Runtime data is written to:

```text
%ProgramData%\ITSolutionNightmare\
├── Logs\
├── Reports\
└── State\
```

No credentials, browser cookies, browser passwords, tokens, private keys, or personal documents are intentionally collected.

## 5. Deployment

### Local technician deployment

1. Copy the folder to a trusted technician location.
2. Right-click `IT-Solution-Nightmare.ps1` and run with PowerShell, or run the CMD launcher.
3. Approve the UAC prompt.
4. Use **1 / F** for the One-Click Full Repair workflow.

For PowerShell 7, launch:

```powershell
pwsh.exe -NoProfile -File .\IT-Solution-Nightmare.ps1
```

The script detects the current PowerShell executable and elevates itself.

### Execution policy

The CMD launcher uses `-ExecutionPolicy Bypass` for the current process only. This does not change the machine's execution-policy configuration.

For enterprise deployment, a signed PowerShell script and an organization-approved execution policy are preferable.

## 6. Trusted one-line launch method

Do **not** publish or use a fabricated repository URL. The project supplied no real GitHub repository/username, so this package deliberately does not invent one.

After the official repository has been created, publish the script over HTTPS and use a launcher that pins the exact official URL and refuses all other hosts/paths.

A safe PowerShell bootstrap pattern is:

```powershell
$OfficialUrl = 'https://raw.githubusercontent.com/<OFFICIAL-OWNER>/<OFFICIAL-REPOSITORY>/<OFFICIAL-REF>/IT-Solution-Nightmare.ps1'
if (-not $OfficialUrl.StartsWith('https://')) { throw 'HTTPS is required.' }
$uri = [Uri]$OfficialUrl
if ($uri.Host -ne 'raw.githubusercontent.com') { throw 'Unexpected download host.' }
$target = Join-Path $env:TEMP ('ITSN-' + [guid]::NewGuid().ToString('N') + '.ps1')
try {
    Invoke-WebRequest -Uri $OfficialUrl -OutFile $target -UseBasicParsing -ErrorAction Stop
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $target
}
finally {
    Remove-Item -LiteralPath $target -Force -ErrorAction SilentlyContinue
}
```

For production use, improve this further by pinning a release/commit and verifying a published SHA-256 hash or Authenticode signature before execution. Do not turn the launcher into a generic "execute any URL" PowerShell downloader.

## 7. Safety model

The tool intentionally does **not**:

- delete Documents, Desktop, Downloads, Pictures, Videos, Music, or user profiles
- delete browser profiles or application data
- format or partition drives
- run destructive `diskpart`
- modify EFI/System/Recovery partitions
- modify BCD
- automatically run `bootrec`
- modify Windows installation media or ISO/USB media
- modify WinRE images
- reset/reinstall Windows
- remove activation/licensing
- uninstall arbitrary applications
- uninstall/delete device drivers
- perform registry cleaning/optimization
- disable Defender, Firewall, UAC, or Windows Update
- collect passwords, cookies, tokens, private keys, or other authentication secrets
- upload logs or telemetry

The required safety statement is:

> The tool does not intentionally delete or modify personal user data. However, no software can guarantee data safety when the underlying storage device or filesystem is physically failing.

### Restore points

Before repair workflows, the tool attempts a Windows System Restore point when the required cmdlets are available. It does not enable or disable System Restore. If a recent restore point exists, it avoids creating another one.

### Windows Update cache

The optional cache reset renames `SoftwareDistribution` and `catroot2` instead of deleting them. The tool never permanently disables Windows Update.

### Disk operations

Normal disk diagnostics use `chkdsk <system-drive> /scan`. Deep `/f /r` is only exposed in Advanced Diagnostics and requires explicit `YES` confirmation.

### Restart

Full Repair requests the normal Windows restart flow after its report is created. The user receives a 30-second countdown and can press `C` to cancel. The tool uses `shutdown /r /t 0`, not `/f`, so it does not intentionally force-close applications.

## 8. Repair modules

| Module | Behavior |
|---|---|
| System inventory | OS/build/RAM/disk/uptime/Pending-Reboot |
| Restore point | Attempts pre-repair point when supported |
| Temp cleanup | Cleans files in `%TEMP%` and `C:\Windows\Temp`; locked files are skipped |
| Disk Cleanup | Uses `cleanmgr.exe /verylowdisk` when available |
| DISM | CheckHealth → ScanHealth → conditional RestoreHealth |
| SFC | `sfc /scannow` |
| Disk | Physical-disk health + `chkdsk <system> /scan` |
| Windows Update | Service diagnostics; optional cache rename/reset |
| Network | adapter/IP/DNS/gateway tests; conditional stack repair |
| Explorer | Starts or user-confirms restart of Explorer |
| Services | Checks important services; starts selected non-security services when stopped |
| Startup | Reports startup entries and performance; does not disable them |
| Devices | Reports PnP devices with non-OK status |
| Health report | Saves a detailed text report |
| Logging | Timestamped operation log with status, exit code and duration |

## 9. Commands used

The implementation can use these built-in Windows tools/cmdlets when available:

- `DISM.exe`
- `sfc.exe`
- `chkdsk.exe`
- `cleanmgr.exe`
- `ipconfig.exe`
- `netsh.exe`
- `nslookup.exe`
- `shutdown.exe`
- `Checkpoint-Computer`
- `Get-ComputerRestorePoint`
- `Get-CimInstance`
- `Get-Service`
- `Start-Service`
- `Stop-Service`
- `Get-NetAdapter`
- `Get-NetIPConfiguration`
- `Test-NetConnection`
- `Resolve-DnsName`
- `Get-PnpDevice`
- `Get-PhysicalDisk`
- `Get-WindowsUpdateLog`
- `Get-Process`

Commands are checked for availability before execution where appropriate.

## 10. Restart requirements

A restart may be needed after:

- Winsock/TCP-IP reset
- some DISM repairs
- disk repair scheduling
- Windows Update/component servicing
- other Windows changes detected by the workflow

Full Repair always offers the requested normal restart countdown at the end.

Deep CHKDSK can require an offline boot-time scan.

The tool does not automatically create a post-reboot scheduled continuation task in v1.0.0. This avoids leaving scheduled-task state behind and keeps the first release strictly local and easy to audit.

## 11. Intentionally NOT automated

- bootrec
- bootsect
- bcdedit
- diskpart
- format
- EFI/BCD/Recovery/WinRE modification
- Windows reset/reinstall
- arbitrary application removal
- driver deletion
- driver downloads
- static-IP changes
- Wi-Fi profile deletion
- registry cleaning
- security-feature disabling
- forced restart/shutdown
- arbitrary remote PowerShell execution
- generic arbitrary-URL execution

## 12. Troubleshooting

### Script does not elevate

Run from a normal Windows console and approve UAC. If UAC is disabled by policy, the script cannot elevate itself.

### Restore point fails

System Restore may be disabled, unavailable, protected by policy, or subject to Windows restore-point limits. The tool records a warning and continues.

### DISM is slow

DISM can legitimately take a long time. Do not terminate it just because the console appears quiet.

### SFC reports corruption

Review the SFC result in the log. The tool does not hide non-zero exit codes.

### Network repair does not restore Internet

Check the physical link, adapter status, gateway, DNS configuration, VPN/security software and upstream network. The tool does not change static IP settings or delete Wi-Fi profiles.

### CHKDSK requests a reboot

Save work and allow Windows to perform the scheduled check. The tool does not interrupt CHKDSK.

### Problem device appears

Use Device Manager and the hardware/vendor's official driver source. The tool does not download or uninstall drivers automatically.

## 13. Version

**1.0.0**

Initial professional helpdesk release.

## 14. Changelog template

```text
1.0.0 - 2026
- Initial release.
- Added modular Windows diagnostics and repair engine.
- Added administrator elevation.
- Added structured logging and health reports.
- Added System Restore point attempt.
- Added conditional DISM repair and SFC.
- Added safe disk diagnostics.
- Added Windows Update diagnostics and optional cache rename.
- Added conditional network repair.
- Added Explorer and service repair.
- Added startup/performance and PnP diagnostics.
- Added safe restart countdown.
- Added explicit destructive-operation safety boundaries.
```

## Architecture inspiration

The project follows the requested high-level concepts of modular functions, reusable console utilities, compatibility handling, categorized helpdesk operations, diagnostics and logging. The supplied repositories were used only as architectural/usability references; their source code is not copied into this project.
