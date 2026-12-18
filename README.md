<img src="Collect%20Printer%20Logs%20Icon.png" alt="Collect Printer Logs" width="128">

# Collect Printer Logs
![platform][platform-Jamf-shield] ![language][language-zshell-shield] ![ui][ui-swiftDialog-shield]

**macOS** script for use in **Jamf** that gathers printer logs, CUPS config files, printer status, and compliance logs into one zip file for troubleshooting printer issues.

---

## Overview

| Script | CUPS Logs | CUPS Config | Printer Status | Compliance Logs | Progress Window | Changes Settings |
|----------|---------------|---------------|---------------|---------------|---------------|---------------|
| Collect Printer Logs | ✅ | ✅ | ✅ | ✅ | ✅ | ❌ |

---

## Table of Contents

- [What It Does](#what-it-does)
- [Where It Looks](#where-it-looks)
- [How It Works](#how-it-works)
- [Usage](#usage)
- [Notes for Developers](#notes-for-developers)

---

## What It Does

- Copies the CUPS error and access logs
- Copies the CUPS config files, including per-printer sharing settings
- Saves the current printer status and global CUPS settings to `state.txt`
- Copies the compliance baseline logs
- Shows a swiftDialog progress window while it works
- Zips everything onto the user's Desktop (or `/Users/Shared` if no one is logged in)

---

## Where It Looks

**Output zip:**
```
~/Desktop/Printer_Logs_<ComputerName>_<date>.zip
/Users/Shared/Printer_Logs_<ComputerName>_<date>.zip   (no one logged in)
```

**System-level paths:**
- `/var/log/cups/error_log`
- `/var/log/cups/access_log`
- `/etc/cups/cupsd.conf`
- `/etc/cups/printers.conf`
- `/Library/Logs/*_baseline.log`

**Commands run (saved to `state.txt`):**
- `/usr/sbin/cupsctl`
- `/usr/bin/lpstat -t`

**swiftDialog:**
- `/usr/local/bin/dialog`
- `/var/tmp/dialog_printer_logs.log` (command file)

**Working folder (removed when done):**
```
/private/tmp/Printer_Logs_<ComputerName>_<date>
```

**Log file:**
```
~/Library/Logs/ORG/Collect Printer Logs <date>.log
/Library/Logs/ORG/Collect Printer Logs <date>.log   (no one logged in)
```

---

## How It Works

1. **Set up**
   - Gets the logged-in user and picks the zip and log locations
   - Creates the log folder and the working folder

2. **Open the progress window**
   - Opens a swiftDialog progress window if a user is logged in and swiftDialog is installed
   - Skips the window (and keeps going) if either is missing

3. **Collect CUPS logs and config**
   - Copies the CUPS logs and config files into the working folder
   - Logs a warning for any file that isn't there

4. **Collect printer status**
   - Saves `cupsctl` output, which shows whether `_share_printers` is on
   - Saves `lpstat -t` output, which lists every printer, its status, and the default printer

5. **Collect compliance logs**
   - Copies every `*_baseline.log` in `/Library/Logs`

6. **Zip it up**
   - Adds this script's own log to the working folder
   - Zips the working folder, sets it to `644`, and gives the user ownership if it's on their Desktop
   - Removes the working folder

7. **Finish**
   - Tells the user where the zip was saved and enables the Done button

---

## Usage

Intended to be deployed as a Jamf policy:

- Must be run as root (needed to read `printers.conf`)
- Self Service (Software Center), in "Admin Tech Tools" as "Collect Printer Logs"
- swiftDialog is optional; without it (or without a logged-in user) the script runs with no window

---

## Notes for Developers

- No Jamf parameters. The compliance log folder is set in `compliance_log_dir` under Global Variables.
- `dialog_steps` is 8: four file copies, two status captures, compliance logs, and the zip. Update it if you add or remove steps.
- The compliance log loop uses the zsh `(N)` glob qualifier, so nothing happens (and no error) if no baseline logs are found.
- The zip name includes the computer name and a timestamp, so running it more than once doesn't overwrite earlier zips.
- Nothing on the Mac computer is changed. The script only reads files and runs read-only commands.

[platform-Jamf-shield]: https://img.shields.io/badge/platform-Jamf-blue
[language-zshell-shield]: https://img.shields.io/badge/language-zshell-green
[ui-swiftDialog-shield]: https://img.shields.io/badge/ui-swiftDialog-yellow