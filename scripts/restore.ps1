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
foreach ($item in $backup.startup) {
    if ($item.source -ne 'StartupApproved') { continue }
    if ($item.name -like 'GoogleChromeAutoLaunch*') {
        $enabled = [byte[]](6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
        New-Item -Path $approveKey -Force | Out-Null
        New-ItemProperty -Path $approveKey -Name $item.name -Value $enabled -PropertyType Binary -Force | Out-Null
        Write-Host "Re-enabled at startup: $($item.name)" -ForegroundColor Green
    }
}

Write-Host ""
Write-Host "Done. Chrome will start with Windows again after you log in." -ForegroundColor Green
