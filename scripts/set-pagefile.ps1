<#
.SYNOPSIS
  Sets a fixed page file ("swap") size on Windows. Requires administrator.

.DESCRIPTION
  The page file is the overflow area on disk that Windows borrows when RAM
  runs out. Windows manages it automatically by default; this script pins it
  to a size you choose instead.

  Pinning it is mostly useful for one reason: the "commit limit" (RAM + page
  file) sets the ceiling on how much memory everything combined may claim. A
  bigger page file raises that ceiling, so programs stop failing with
  "out of memory" when they briefly ask for more than 8 GB.

  It does NOT make a RAM-starved machine fast. When the page file is actually
  used, data moves at SSD speed instead of RAM speed. Treat this as a safety
  net, not an upgrade.

.PARAMETER InitialSizeMB
  Size the page file is created at. Default 8192 MB (1x a typical 8 GB of RAM).

.PARAMETER MaximumSizeMB
  Ceiling Windows may grow it to. Default 16384 MB (2x).

.PARAMETER Drive
  Which drive holds pagefile.sys. Default C.

.PARAMETER Restore
  Hand the page file back to automatic Windows management.

.EXAMPLE
  .\set-pagefile.ps1
  .\set-pagefile.ps1 -InitialSizeMB 12288 -MaximumSizeMB 24576
  .\set-pagefile.ps1 -Restore

.NOTES
  A restart is required before the new size takes effect.
#>

[CmdletBinding()]
param(
    [int]$InitialSizeMB = 8192,
    [int]$MaximumSizeMB = 16384,
    [ValidatePattern('^[A-Za-z]$')]
    [string]$Drive = 'C',
    [switch]$Restore
)

$ErrorActionPreference = 'Stop'

# ------------------------------------------------------------------ guard ---
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "This script must run as administrator." -ForegroundColor Red
    Write-Host "Right-click PowerShell -> 'Run as administrator', then try again."
    exit 1
}

if ($InitialSizeMB -ge $MaximumSizeMB) {
    Write-Host "InitialSizeMB must be smaller than MaximumSizeMB." -ForegroundColor Red
    exit 1
}

$pageFile = "${Drive}:\pagefile.sys"
$cs = Get-CimInstance Win32_ComputerSystem

# --------------------------------------------------------------- restore ----
if ($Restore) {
    Write-Host "Handing the page file back to Windows..." -ForegroundColor Cyan
    Set-CimInstance -InputObject $cs -Property @{ AutomaticManagedPagefile = $true }
    Write-Host "Done. Windows manages the page file again (takes effect after a restart)." -ForegroundColor Green
    exit 0
}

# ---------------------------------------------------------------- apply ----
$vol = Get-Volume -DriveLetter $Drive -ErrorAction Stop
$freeGB = [math]::Round($vol.SizeRemaining / 1GB, 1)
Write-Host ("Drive {0}: has {1} GB free" -f $Drive, $freeGB)

if ($freeGB -lt [math]::Round($MaximumSizeMB / 1024, 1) + 5) {
    Write-Host "Not enough free space for a ${MaximumSizeMB} MB ceiling plus 5 GB headroom." -ForegroundColor Red
    exit 1
}

# 1. Stop Windows from managing it, or our setting gets overwritten.
if ($cs.AutomaticManagedPagefile) {
    Write-Host "Turning off automatic management..."
    Set-CimInstance -InputObject $cs -Property @{ AutomaticManagedPagefile = $false }
}

# 2. Pin the size.
$existing = Get-CimInstance Win32_PageFileSetting -Filter "Name='$($pageFile -replace '\\','\\')'"

if ($existing) {
    Write-Host ("Updating {0}: {1} MB -> {2} MB max" -f $existing.Name, $existing.InitialSize, $MaximumSizeMB)
    Set-CimInstance -InputObject $existing -Property @{
        InitialSize = $InitialSizeMB
        MaximumSize = $MaximumSizeMB
    }
} else {
    Write-Host "Creating page file setting for $pageFile"
    New-CimInstance -ClassName Win32_PageFileSetting -Property @{
        Name        = $pageFile
        InitialSize = $InitialSizeMB
        MaximumSize = $MaximumSizeMB
    } | Out-Null
}

# --------------------------------------------------------------- verify ----
Write-Host ""
Write-Host "Requested setting:" -ForegroundColor Cyan
Get-CimInstance Win32_PageFileSetting |
    Select-Object Name, InitialSize, MaximumSize |
    Format-Table -AutoSize | Out-String -Width 80 | Write-Host

Write-Host "A RESTART is required before the new size takes effect." -ForegroundColor Yellow
Write-Host "To undo: .\set-pagefile.ps1 -Restore" -ForegroundColor Green
