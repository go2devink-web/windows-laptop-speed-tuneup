# Windows Laptop Speed Tune-Up

Small, safe, **reversible** scripts that find out why a Windows 11 laptop feels
slow, and fix the usual causes without installing anything or taking risky
shortcuts.

Built for (and tested on) a **Dell Inspiron 5593**, Windows 11, 8 GB RAM,
Intel i7-1065G7. The scripts are generic enough to run on any Windows 11 PC.

> **What this is not:** "PC cleaner" software. No registry "optimisers", no
> services turned off at random, no uninstalling things behind your back.
> Every change is one that Windows' own Task Manager could make, and every
> change can be undone.

---

## The problem it found

The laptop had 8 GB of RAM and was using **12.9 GB** worth of memory — Windows
was constantly writing data out to the page file (the slow on-disk overflow
area), so everything stuttered. On top of that:

| Finding | Why it slowed things down |
| --- | --- |
| Chrome started itself at every login and opened 19 background processes (~1.4 GB) | Memory was gone before any real work began |
| 4 days of uptime with a Windows update waiting for a restart | Long-running processes leak memory; the update can't finish until the restart |
| 660 MB of junk in the Temp folder | Wasted disk churn |
| CPU pinned at 100% while running *below* its rated clock speed | Normal for a thin laptop under heavy load — a heat/long-session symptom, not a setting |

The single biggest fact: **the machine has 8 GB of RAM, one stick fitted, and
one empty slot.** No software trick beats adding a matching 8 GB stick.

A second pass (same day, 4.5 days of uptime) found the same pattern again:
Chrome, Roblox and Adobe CCXProcess had all put themselves back into the
login list, Windows was still waiting for its restart, and Temp had refilled
to 410 MB. Cleaning those plus disabling all three startup entries is what
`tuneup.ps1` now does.

---

## How to use it

Open PowerShell in this folder. **No administrator rights needed.**

### 1. Check first (changes nothing)

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\check.ps1
```

Prints RAM pressure, free memory slots, CPU throttling, disk space, which
startup programs are on, uptime, and your biggest memory users.

### 2. Apply the safe fixes

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\tuneup.ps1
```

Does three things:

1. **Stops the known background hogs from loading at login** — Chrome
   auto-launch, `RobloxPlayerBeta` and Adobe `CCXProcess`. Nothing is
   uninstalled; bookmarks and app settings are untouched. You open each app
   when you want it. They stay listed in Task Manager → Startup, switched to
   "Disabled", so you can flip any of them back on with one click.
2. **Empties your personal Temp folder**, skipping files that are in use.
3. **Tells you if a restart is pending** and how long the PC has been up.

Want to preview without changing anything?

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\tuneup.ps1 -WhatIfOnly
```

### 3. Undo

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\restore.ps1
```

Puts startup programs back the way they were. It reads the JSON backup that
`tuneup.ps1` writes to `backup/` before touching anything.

### 4. Optional: raise the page file ("swap")

Needs administrator, and a restart afterwards.

```powershell
# run PowerShell as administrator, in this folder
powershell -ExecutionPolicy Bypass -File .\scripts\set-pagefile.ps1
```

Defaults to **8192 MB initial / 16384 MB max** on `C:`. Override:

```powershell
.\scripts\set-pagefile.ps1 -InitialSizeMB 12288 -MaximumSizeMB 24576
```

Undo (back to Windows-managed):

```powershell
.\scripts\set-pagefile.ps1 -Restore
```

**Be honest with yourself about what this does.** The page file is the overflow
area on disk. Its size sets the *commit limit* — the total amount of memory all
programs together may claim. Raising it stops "out of memory" failures when
things briefly ask for more than 8 GB. It does **not** make the machine faster:
when the page file is actually used, data moves at SSD speed rather than RAM
speed. On a machine measured with only 575 MB of a 5.5 GB page file in use, the
disk overflow was not the bottleneck — the 8 GB of physical RAM was.

---

## Realistic expectations

The tune-up freed about 660 MB of disk and stopped roughly 1.4 GB of Chrome
from loading at boot. That helps — but **it does not fix 8 GB of RAM**. On a
16 GB workload, 8 GB of physical memory means the disk is always involved.

Two things actually change how the laptop feels:

1. **Add a RAM stick.** This model has 2 slots, 1 used, max 32 GB, currently
   one 8 GB DDR4-2667 SO-DIMM. An 8 GB DDR4-2667 SO-DIMM (laptop size,
   "SO-DIMM") takes it to 16 GB. Matched pairs run best.
2. **Restart properly now and then** — especially when Windows says an update
   is waiting.

Free wins after that: close Roblox Studio when not in use, and keep a couple of
Chrome tabs rather than thirty.

---

## Files

| Path | What it does |
| --- | --- |
| `scripts/check.ps1` | Read-only diagnosis. Changes nothing. |
| `scripts/tuneup.ps1` | Applies the safe fixes, backs up first. |
| `scripts/restore.ps1` | Reverts the startup changes. |
| `scripts/set-pagefile.ps1` | Sets a fixed page file size, or restores automatic. Needs admin. |
| `backup/` | Created at run time. Machine-specific, ignored by git. |

## Status

Tested on a Dell Inspiron 5593 running Windows 11 (build 26300). See
[WORKLOG.md](WORKLOG.md) for what has been run and when.
