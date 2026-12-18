#!/bin/zsh --no-rcs

####################################################################################################
#
# Collect Printer Logs
#
####################################################################################################
#
# Description
#
#   Gathers CUPS logs, CUPS config files, printer status, and Jamf compliance logs, then zips
#   everything to the user's Desktop (or /Users/Shared if no one is logged in) so it can be
#   pulled off the computer for troubleshooting printer issues.
#
####################################################################################################
#
# HISTORY
#
#   Version 1.0.0, 12.17.2026, Mike Fredette (@beatlemike)
#
####################################################################################################

####################################################################################################
#
# Global Variables
#
####################################################################################################

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Variable Types
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Computer name (ORG naming is S + asset tag) and timestamp for the zip name
computer_name=$(/usr/sbin/scutil --get ComputerName)
timestamp=$(/bin/date "+%Y-%m-%d_%H.%M.%S")

# Working folder, output files, and final zip location
work_dir="/private/tmp/Printer_Logs_${computer_name}_${timestamp}"
state_file="$work_dir/state.txt"
zip_name="Printer_Logs_${computer_name}_${timestamp}.zip"

# Folder holding the *_baseline.log files
compliance_log_dir="/Library/Logs"

# swiftDialog binary, command file, and total progress steps
dialog_binary="/usr/local/bin/dialog"
dialog_command_file="/var/tmp/dialog_printer_logs.log"
dialog_steps=8
show_dialog=false

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# User
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Get the logged in user and their home folder
logged_in_user=$(/usr/bin/stat -f %Su /dev/console)
user_home=$(/usr/bin/dscl . -read "/Users/$logged_in_user" NFSHomeDirectory | /usr/bin/awk '{print $2}')

# Save the zip to the user's Desktop if someone's logged in, otherwise /Users/Shared
if [[ -z "$logged_in_user" || "$logged_in_user" == "root" || "$logged_in_user" == "loginwindow" ]]; then
	zip_path="/Users/Shared/$zip_name"
else
	zip_path="$user_home/Desktop/$zip_name"
fi

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Logging
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Use the user's Logs folder if someone's logged in, otherwise the system Logs folder
if [[ -z "$logged_in_user" || "$logged_in_user" == "root" || "$logged_in_user" == "loginwindow" ]]; then
	log_dir="/Library/Logs/ORG"
else
	log_dir="$user_home/Library/Logs/ORG"
fi
log_name="Collect Printer Logs $(/bin/date "+%Y-%m-%d %H.%M.%S").log"
logfile="$log_dir/$log_name"

####################################################################################################
#
# Functions
#
####################################################################################################

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Logging
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Logs a timestamped message to terminal
logMe() {
	local msg="$1"
	local notimestamp="$2"

	if [[ -z "$msg" || -n "$notimestamp" ]]; then
		echo "$msg"
		[[ -n "$logfile" ]] && echo "$msg" >> "$logfile"
		return
	fi

	local ts
	ts=$(date "+%b %e %T")

	echo "$ts $msg"
	[[ -n "$logfile" ]] && echo "$ts $msg" >> "$logfile"
}

# Logs a success message
logSuccess() {
	logMe "✅ $1"
}

# Logs a warning message
logWarn() {
	logMe "⚠️ $1"
}

# Logs an error message
logError() {
	logMe "❌ $1"
}

# Logs the closing banner and exits with the given code
exitScript() {
	logMe ""
	logMe "================================================================" "banner"
	if [[ "$1" -eq 0 ]]; then
		logMe " ✅ Collect Printer Logs Complete" "banner"
	else
		logMe " ❌ Collect Printer Logs Failed ($1)" "banner"
	fi
	logMe "================================================================" "banner"

	exit "$1"
}

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# swiftDialog
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Opens the progress window (only if a user is logged in and swiftDialog is installed)
startDialog() {
	if [[ -z "$logged_in_user" || "$logged_in_user" == "root" || "$logged_in_user" == "loginwindow" ]]; then
		logWarn "No user logged in, skipping progress window"
		return
	fi

	if [[ ! -x "$dialog_binary" ]]; then
		logWarn "swiftDialog not installed, skipping progress window"
		return
	fi

	# Start with a fresh command file
	/bin/rm -f "$dialog_command_file"
	/usr/bin/touch "$dialog_command_file"
	/bin/chmod 644 "$dialog_command_file"

	"$dialog_binary" \
		--title "Collecting Logs" \
		--message "IT is collecting some logs to help troubleshoot your printer. This only takes a minute, you can keep working." \
		--icon "SF=printer" \
		--progress "$dialog_steps" \
		--progresstext "Starting..." \
		--button1text "Done" \
		--button1disabled \
		--moveable \
		--ontop \
		--width 500 \
		--height 260 \
		--commandfile "$dialog_command_file" &

	show_dialog=true
	sleep 1
	logSuccess "Progress window opened"
}

# Sends a command to the progress window (does nothing if it isn't open)
updateDialog() {
	[[ "$show_dialog" == true ]] || return
	echo "$1" >> "$dialog_command_file"
	sleep 0.2
}

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Capture
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Copies a file into the working folder if it exists
copyFile() {
	local source_file="$1"

	updateDialog "progresstext: Copying ${source_file:t}..."

	if [[ -f "$source_file" ]]; then
		/bin/cp "$source_file" "$work_dir/"
		logSuccess "Copied $source_file"
	else
		logWarn "Not found: $source_file"
	fi
}

# Runs a command and appends its output to the state file under a header
captureCmd() {
	local label="$1"
	shift

	updateDialog "progresstext: Checking $label..."

	echo "===== $label =====" >> "$state_file"
	"$@" >> "$state_file" 2>&1
	echo "" >> "$state_file"

	updateDialog "progress: increment"
	logSuccess "Captured: $label"
}

####################################################################################################
#
# Do The Thing
#
####################################################################################################

/bin/mkdir -p "$log_dir"
[[ "$log_dir" == "$user_home"* ]] && /usr/sbin/chown -R "$logged_in_user" "$log_dir"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Begin Log
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "================================================================" "banner"
logMe " Collect Printer Logs" "banner"
logMe "================================================================" "banner"
logMe ""

logSuccess "Computer: $computer_name"
logSuccess "Logged in user: $logged_in_user"
logMe ""

# Make the working folder
/bin/mkdir -p "$work_dir"

# Open the progress window
startDialog
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# CUPS Logs and Config
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " CUPS Logs and Config" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

copyFile "/var/log/cups/error_log"
updateDialog "progress: increment"
copyFile "/var/log/cups/access_log"
updateDialog "progress: increment"
copyFile "/etc/cups/cupsd.conf"
updateDialog "progress: increment"
copyFile "/etc/cups/printers.conf"
updateDialog "progress: increment"

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Printer Status
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe ""
logMe "----------------------------------------------------------------" "banner"
logMe " Printer Status" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

# Global CUPS settings, including _share_printers
captureCmd "CUPS Settings" /usr/sbin/cupsctl

# Every printer, its status, and the default printer
captureCmd "Printer Status" /usr/bin/lpstat -t

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Compliance Logs
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe ""
logMe "----------------------------------------------------------------" "banner"
logMe " Compliance Logs" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

# Grab every mSCP baseline log (the (N) means "no error if nothing matches")
for compliance_log in "$compliance_log_dir"/*_baseline.log(N); do
	copyFile "$compliance_log"
done
updateDialog "progress: 7"

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Zip It Up
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe ""
logMe "----------------------------------------------------------------" "banner"
logMe " Zip It Up" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

updateDialog "progresstext: Zipping everything up..."

# Copy this script's log into the bundle too
/bin/cp "$logfile" "$work_dir/" 2>/dev/null

if /usr/bin/ditto -c -k --keepParent "$work_dir" "$zip_path"; then
	/bin/chmod 644 "$zip_path"

	# Give the user ownership if it landed on their Desktop
	[[ "$zip_path" == "$user_home"* ]] && /usr/sbin/chown "$logged_in_user" "$zip_path"

	logSuccess "Zip saved: $zip_path"
else
	updateDialog "quit:"
	logError "Failed to create zip" && exitScript 1
fi

# Clean up the working folder
/bin/rm -rf "$work_dir"
logSuccess "Cleaned up working folder"

# Let the user know it's done and enable the Done button
updateDialog "progress: $dialog_steps"
updateDialog "progresstext: All done!"
updateDialog "message: All done! The logs were saved to your Desktop as **$zip_name**. Please send that file to IT."
updateDialog "button1: enable"

####################################################################################################
#
# Exit
#
####################################################################################################

exitScript 0