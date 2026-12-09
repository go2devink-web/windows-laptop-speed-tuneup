# Work Log

## 2026-12-09 — First session: diagnose and safe tune-up

**Machine:** Dell Inspiron 5593, Windows 11 Home Single Language (build 26300),
Intel i7-1065G7 (4c/8t, 1.3–1.5 GHz base), 8 GB RAM (1 of 2 slots used),
Samsung PM991 512 GB NVMe SSD. Two drives: C: 183 GB (56 GB free), D: 293 GB.

### Diagnosis

- RAM: 7.8 GB total, 0.5 GB free, 12.9 GB committed — heavily over-committed,
  page file at 5.2 GB. This is the root cause of the slowness.
- Uptime 105 hours (~4.4 days) with a CBS "reboot pending" flag from a staged
  Windows update.
- CPU: rated 1498 MHz, running ~1298 MHz at 100% load — below base clock while
  saturated, i.e. throttling under sustained load. Not fixable by a setting.
- Startup programs: OneDrive, Adobe CCXProcess, Roblox tray, and Microsoft Edge
  auto-launch were already disabled by the user. **Chrome auto-launch was the
  only one still enabled** and was starting ~19 processes (~1.4 GB) at login.
- Temp folder: 660 MB.
- Scheduled tasks failing with access-denied codes (SilentCleanup,
  StorageSense, Notifications) — these need elevation; harmless.
- Memory slots: 2 total, 1 in use (8 GB DDR4-2667 Kingston). Max 32 GB.

### Actions taken

1. Backed up the `HKCU\...\Run` and `...\StartupApproved\Run` keys to
   `backup/startup-backup.json`.
2. Disabled Chrome auto-launch at startup via the StartupApproved binary flag
   (byte 0 = 2). Chrome itself untouched. Verified.
3. Cleaned `%TEMP%` files older than one day — freed 660 MB.
4. Did **not** reboot (needs the user's go-ahead) and did **not** kill running
   apps (Roblox Studio was open with an unsaved-looking session).

### Result

- Chrome no longer loads at login.
- Temp cleared (660 MB → 0 at the time; opencode/T3 Code churn it back up
  within minutes, which shows most temp growth is tool output, not junk).
- Free RAM 0.5 GB → 1.2 GB after Chrome exited.
- Total committed memory still far above physical RAM — as expected on 8 GB.

## 2026-12-09 — Page file raised to 8/16 GB

**Before:** system-managed, 5533 MB allocated, only 575 MB in use (peak 1535 MB).
Commit limit 13.2 GB, 11.8 GB committed — just 1.4 GB of headroom.

**Action:** added `scripts/set-pagefile.ps1`, ran it elevated. Turned off
automatic management and pinned `C:\pagefile.sys` to **initial 8192 MB, maximum
16384 MB**. 55 GB free on C:, so the 16 GB ceiling is comfortable. Commit limit
should rise to roughly 24 GB.

**Caveat recorded deliberately:** page file usage was low, so the disk overflow
was not the bottleneck. This raises the crash ceiling; it does not add speed.
Physical RAM remains the real limit.

**Pending:** restart required for the new size to take effect.

### Next

- [ ] User restarts to clear the pending update and reclaim leaked memory.
- [ ] Add a second 8 GB DDR4-2667 SO-DIMM (free slot) → 16 GB. Biggest win by
      far; nothing else comes close.
- [ ] Optional: check thermal throttling with a stress test + temperature log
      before/after a fan/vent clean-out.
- [ ] Optional: `DISM /Online /Cleanup-Image /StartComponentCleanup` (needs
      admin) if C: free space drops below ~25%.
