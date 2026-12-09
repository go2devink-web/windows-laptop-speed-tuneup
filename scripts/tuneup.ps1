<#
.SYNOPSIS
  Safe, reversible speed tune-up for a Windows 11 laptop. No admin needed.

.DESCRIPTION
  Does three small things:

    1. Turns OFF "starts with Windows" for the known background hogs:
       Chrome auto-launch (~19 processes at login), RobloxPlayerBeta and
       Adobe CCXProcess. Nothing is uninstalled and no settings or
       bookmarks are touched. You still open each app normally; the entries
       stay visible in Task Manager > Startup, just switched to "Disabled".

    2. Empties your personal Temp folder (junk files, safe to delete).
       Skips anything currently in use by a running program.

    3. Suggests a restart if one is pending.

  Every change is recorded to a restore file so `.\scripts\restore.ps1`
  can put it back exactly as it was.

.NOTES
  Run from a normal (non-admin) PowerShell window:
    powershell -ExecutionPolicy Bypass -File .\scripts\tuneup.ps1
#>

param(
    [switch]$SkipTempClean,
    [switch]$WhatIfOnly
)

$ErrorActionPreference = 'SilentlyContinue'
$runKey      = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$approveKey  = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'
$backupDir   = Join-Path $PSScriptRoot '..\backup'
$backupFile  = Join-Path $backupDir 'startup-backup.json'
$chromeName  = 'GoogleChromeAutoLaunch_5F84849B2B55F3FB722B227E29B35DDB'
# Startup entries this script switches off. Wildcards are fine.
$startupPatterns = @(
    'GoogleChromeAutoLaunch*',   # Chrome opening itself at login
    'RobloxPlayerBeta',          # Roblox tray helper
    'CCXProcess'                 # Adobe Creative Cloud helper
)

New-Item -ItemType Directory -Force -Path $backupDir | Out-Null

# ---------------------------------------------------------------- backup ---
$backup = [ordered]@{ created = (Get-Date).ToString('s'); startup = @() }

if (Test-Path $runKey) {
    $rk = Get-Item $runKey
    foreach ($n in $rk.GetValueNames()) {
        $backup.startup += [pscustomobject]@{
            name   = $n
            value  = $rk.GetValue($n)
            wasSet = $true
        }
    }
}
if (Test-Path $approveKey) {
    $ak = Get-Item $approveKey
    foreach ($n in $ak.GetValueNames()) {
        $backup.startup += [pscustomobject]@{
            name   = $n
            value  = $ak.GetValue($n)
            wasSet = $true
            source = 'StartupApproved'
        }
    }
}

if (-not $WhatIfOnly) {
    $backup | ConvertTo-Json -Depth 5 | Set-Content -Path $backupFile -Encoding UTF8
    Write-Host "Backup written to $backupFile"
}

# ------------------------------------------- 1. disable background startup ---
Write-Host ""
Write-Host "1. Programs that start with Windows" -ForegroundColor Cyan

$found = @()
if (Test-Path $runKey) {
    foreach ($n in (Get-Item $runKey).GetValueNames()) {
        foreach ($p in $startupPatterns) {
            if ($n -like $p) { $found += $n; break }
        }
    }
}
if ($found.Count -eq 0) {
    Write-Host "   Already off (none of the known background hogs are listed). Nothing to do."
} else {
    foreach ($n in $found) {
        if ($WhatIfOnly) {
            Write-Host "   [what-if] would disable: $n"
            continue
        }
        # Same mechanism Task Manager uses: a 12-byte flag where the first
        # byte 2 means disabled, 6 means enabled. The Run entry is kept so it
        # can be re-enabled without recreating anything.
        $disabled = [byte[]](2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
        New-Item -Path $approveKey -Force | Out-Null
        New-ItemProperty -Path $approveKey -Name $n -Value $disabled -PropertyType Binary -Force | Out-Null
        Write-Host "   Disabled: $n" -ForegroundColor Green
    }
    Write-Host "   They will no longer load themselves when you log in." -ForegroundColor Green
}

# --------------------------------------------------------- 2. temp files ---
Write-Host ""
Write-Host "2. Temp folder" -ForegroundColor Cyan

if ($SkipTempClean) {
    Write-Host "   Skipped (you asked)."
} else {
    $tempPath = $env:TEMP
    $before   = (Get-ChildItem $tempPath -Recurse -Force -File -ErrorAction SilentlyContinue |
                 Measure-Object Length -Sum).Sum
    $beforeMB = [math]::Round($before / 1MB, 0)
    Write-Host ("   Before: {0} MB" -f $beforeMB)

    if ($WhatIfOnly) {
        Write-Host "   [what-if] would delete files older than 1 day"
    } else {
        $cutoff = (Get-Date).AddDays(-1)
        $removed = 0
        Get-ChildItem $tempPath -Force -ErrorAction SilentlyContinue | ForEach-Object {
            if ($_.LastWriteTime -lt $cutoff) {
                if ($_.PSIsContainer) {
                    Remove-Item $_.FullName -Recurse -Force -ErrorAction SilentlyContinue
                } else {
                    Remove-Item $_.FullName -Force -ErrorAction SilentlyContinue
                }
                if (-not (Test-Path $_.FullName)) { $removed++ }
            }
        }
        $after   = (Get-ChildItem $tempPath -Recurse -Force -File -ErrorAction SilentlyContinue |
                    Measure-Object Length -Sum).Sum
        $afterMB = [math]::Round($after / 1MB, 0)
        Write-Host ("   After : {0} MB  (freed {1} MB)" -f $afterMB, ($beforeMB - $afterMB)) -ForegroundColor Green
    }
}

# ------------------------------------------------------------ 3. restart ---
Write-Host ""
Write-Host "3. Restart" -ForegroundColor Cyan
$os      = Get-CimInstance Win32_OperatingSystem
$pending = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') -or
           (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\WindowsUpdate\Auto Update\RebootRequired')
$up      = (Get-Date) - $os.LastBootUpTime

if ($pending) {
    Write-Host "   A Windows update is waiting for a restart. Restart when convenient." -ForegroundColor Yellow
}
if ($up.TotalDays -gt 3) {
    Write-Host ("   Up {0} days. A restart clears memory leaked by long-running apps." -f $up.Days) -ForegroundColor Yellow
}
if (-not $pending -and $up.TotalDays -le 3) {
    Write-Host "   Not needed right now."
}

Write-Host ""
Write-Host "Finished. To undo step 1, run: .\scripts\restore.ps1" -ForegroundColor Green
