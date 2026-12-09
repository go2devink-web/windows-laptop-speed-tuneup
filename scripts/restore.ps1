<#
.SYNOPSIS
  Undo everything tuneup.ps1 changed.

.DESCRIPTION
  Re-enables programs that tuneup.ps1 turned off at startup, using the
  backup file it wrote. Temp files cannot be restored (they were junk),
  but nothing else is affected.

.NOTES
  Run from a normal (non-admin) PowerShell window:
    powershell -ExecutionPolicy Bypass -File .\scripts\restore.ps1
#>

$ErrorActionPreference = 'SilentlyContinue'
$runKey     = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$approveKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'
$backupFile = Join-Path $PSScriptRoot '..\backup\startup-backup.json'

if (-not (Test-Path $backupFile)) {
    Write-Host "No backup file at $backupFile - nothing to restore." -ForegroundColor Yellow
    exit 1
}

$backup = Get-Content $backupFile -Raw | ConvertFrom-Json
Write-Host "Backup from $($backup.created)"
Write-Host ""

# Turn everything back on.
$patterns = @('GoogleChromeAutoLaunch*', 'RobloxPlayerBeta', 'CCXProcess')
foreach ($item in $backup.startup) {
    if ($item.source -eq 'StartupApproved') { continue }
    foreach ($p in $patterns) {
        if ($item.name -like $p) {
            # If the Run entry was removed entirely, put the original value back.
            if (-not (Get-ItemProperty -Path $runKey -Name $item.name -ErrorAction SilentlyContinue)) {
                New-ItemProperty -Path $runKey -Name $item.name -Value $item.value -PropertyType String -Force | Out-Null
                Write-Host "Restored Run entry: $($item.name)" -ForegroundColor Green
            }
            $enabled = [byte[]](6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
            New-Item -Path $approveKey -Force | Out-Null
            New-ItemProperty -Path $approveKey -Name $item.name -Value $enabled -PropertyType Binary -Force | Out-Null
            Write-Host "Re-enabled at startup: $($item.name)" -ForegroundColor Green
            break
        }
    }
}

Write-Host ""
Write-Host "Done. Those apps will start with Windows again after you log in." -ForegroundColor Green
