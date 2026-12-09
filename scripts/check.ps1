<#
.SYNOPSIS
  Read-only health check: reports the things that usually make a Windows
  laptop feel slow.

.DESCRIPTION
  Changes nothing. Safe to run any time.

  Reports: RAM pressure, CPU clock vs base clock (throttling), disk free
  space, startup programs that are switched on, uptime, pending reboot,
  and the biggest memory users right now.

.NOTES
  Run from a normal (non-admin) PowerShell window:
    powershell -ExecutionPolicy Bypass -File .\scripts\check.ps1
#>

$ErrorActionPreference = 'SilentlyContinue'

function Section($title) {
    Write-Host ""
    Write-Host "== $title ==" -ForegroundColor Cyan
}

Section 'MACHINE'
$os  = Get-CimInstance Win32_OperatingSystem
$cs  = Get-CimInstance Win32_ComputerSystem
$cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
Write-Host "$($cs.Manufacturer) $($cs.Model)"
Write-Host "$($os.Caption) build $($os.BuildNumber)"
Write-Host "CPU: $($cpu.Name)"

Section 'MEMORY  (the usual bottleneck on 8 GB laptops)'
$totalGB = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
$freeGB  = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
Write-Host ("Physical RAM : {0} GB" -f $totalGB)
Write-Host ("Free right now: {0} GB" -f $freeGB)
$commitGB = [math]::Round($os.TotalVirtualMemorySize / 1MB, 1)
Write-Host ("Committed (RAM + page file in use): {0} GB" -f $commitGB)

if ($commitGB -gt $totalGB) {
    Write-Host "  -> Over-committed. Windows is shuffling data to disk, which is slow." -ForegroundColor Yellow
}
if ($freeGB -lt 1) {
    Write-Host "  -> Under 1 GB free. This is the main reason it feels sluggish." -ForegroundColor Yellow
}

Write-Host ""
Write-Host "Installed memory sticks:"
Get-CimInstance Win32_PhysicalMemory | ForEach-Object {
    Write-Host ("  {0}: {1} GB @ {2} MHz ({3})" -f $_.DeviceLocator,
        [math]::Round($_.Capacity / 1GB, 0), $_.Speed, $_.Manufacturer)
}
$slots = (Get-CimInstance Win32_PhysicalMemoryArray).MemoryDevices
$used  = (Get-CimInstance Win32_PhysicalMemory | Measure-Object).Count
Write-Host "  Slots: $used of $slots in use"
if ($used -lt $slots) {
    Write-Host "  -> A slot is free. Adding a matching stick is the biggest possible speed-up." -ForegroundColor Green
}

Section 'CPU THROTTLING'
Write-Host ("Rated speed : {0} MHz" -f $cpu.MaxClockSpeed)
Write-Host ("Current speed: {0} MHz  (load {1}%)" -f $cpu.CurrentClockSpeed, $cpu.LoadPercentage)
if ($cpu.CurrentClockSpeed -lt $cpu.MaxClockSpeed) {
    Write-Host "  -> Running below its rated speed. Normal when idle; a problem if it stays low under load (heat)." -ForegroundColor Yellow
}

Section 'DISKS'
Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | ForEach-Object {
    $pct  = [math]::Round($_.FreeSpace / $_.Size * 100, 0)
    $free = [math]::Round($_.FreeSpace / 1GB, 1)
    Write-Host ("{0}  {1} GB free of {2} GB ({3}%)" -f $_.DeviceID, $free,
        [math]::Round($_.Size / 1GB, 0), $pct)
    if ($pct -lt 15) { Write-Host "  -> Getting full; Windows slows down when a drive is this tight." -ForegroundColor Yellow }
}
Get-PhysicalDisk | ForEach-Object {
    Write-Host ("  {0} - {1}" -f $_.FriendlyName, $_.MediaType)
}

Section 'STARTUP PROGRAMS THAT ARE SWITCHED ON'
$runKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'
$approved = @{}
if (Test-Path $runKey) {
    $k = Get-Item $runKey
    foreach ($n in $k.GetValueNames()) { $approved[$n] = $k.GetValue($n)[0] }
}
Get-CimInstance Win32_StartupCommand | ForEach-Object {
    $state = 'on'
    if ($approved.ContainsKey($_.Name) -and $approved[$_.Name] -eq 2) { $state = 'off' }
    Write-Host ("  [{0}] {1}" -f $state, $_.Name)
}
Write-Host "  ([on] = starts with Windows and takes memory before you ask for it)"

Section 'UPTIME / REBOOT'
$up = (Get-Date) - $os.LastBootUpTime
Write-Host ("Up {0} days {1} hours" -f $up.Days, $up.Hours)
$pending = Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending'
$wu      = Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\WindowsUpdate\Auto Update\RebootRequired'
Write-Host ("Update waiting for a restart: {0}" -f ($pending -or $wu))
if ($pending -or $wu) { Write-Host "  -> A restart finishes the install and clears the leak-prone memory." -ForegroundColor Yellow }

Section 'BIGGEST MEMORY USERS RIGHT NOW'
Get-Process | Group-Object ProcessName | ForEach-Object {
    [pscustomobject]@{
        App     = $_.Name
        Windows = $_.Count
        MB      = [math]::Round((($_.Group | Measure-Object WorkingSet64 -Sum).Sum) / 1MB, 0)
    }
} | Sort-Object MB -Descending | Select-Object -First 10 | Format-Table -AutoSize | Out-String -Width 80 | Write-Host

Write-Host "Done. Nothing was changed." -ForegroundColor Green
