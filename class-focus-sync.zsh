#!/bin/zsh
# Pause Stretchly while a macOS Focus is on, or at times you schedule.
# launchd runs this every minute. See README.md.
set -eu

config_file=${STRETCHLY_SYNC_CONFIG:-$HOME/.config/stretchly-focus-sync/schedule.conf}
state_file=${STRETCHLY_SYNC_STATE:-$HOME/Library/Application Support/stretchly/class-focus-sync.state}
stretchly_bin=${STRETCHLY_SYNC_BIN:-/Applications/Stretchly.app/Contents/MacOS/Stretchly}
shortcuts_bin=${STRETCHLY_SYNC_SHORTCUTS:-/usr/bin/shortcuts}
today=${STRETCHLY_SYNC_DATE:-$(date +%Y%m%d)}
weekday=${STRETCHLY_SYNC_WEEKDAY:-$(date +%u)}
yesterday=$(( weekday == 1 ? 7 : weekday - 1 ))
hhmm=${STRETCHLY_SYNC_HHMM:-$(date +%H%M)}
minutes=$((10#${hhmm[1,2]} * 60 + 10#${hhmm[3,4]}))

# Your times live in a separate file. Without one, only Focus counts.
resume_on=0
pause_times=()
if [[ -r $config_file ]]; then
  source "$config_file"
fi
resume_on=${resume_on//-/}
if [[ $resume_on != <-> ]]; then
  print -u2 -- "Bad resume_on date in $config_file: $resume_on"
  exit 1
fi

should_pause=false
for entry in $pause_times; do
  if [[ ! $entry =~ '^([1-7]+) ([0-2][0-9])([0-5][0-9])-([0-2][0-9])([0-5][0-9])$' ]]; then
    print -u2 -- "Bad pause_times entry in $config_file: $entry"
    exit 1
  fi
  days=$match[1]
  start=$((10#$match[2] * 60 + 10#$match[3]))
  end=$((10#$match[4] * 60 + 10#$match[5]))
  if (( start < end )); then
    if [[ $days == *$weekday* ]] && (( minutes >= start && minutes < end )); then
      should_pause=true
    fi
  # Past midnight: the evening belongs to today, the morning to yesterday.
  elif [[ $days == *$weekday* ]] && (( minutes >= start )); then
    should_pause=true
  elif [[ $days == *$yesterday* ]] && (( minutes < end )); then
    should_pause=true
  fi
done

# Before resume_on nothing pauses Stretchly, not even a Focus.
on_break=false
if (( today < resume_on )); then
  on_break=true
  should_pause=false
fi

# Only ask macOS for the active Focus when the schedule has not already decided.
# Every run of the Shortcut starts a Live Activity, and macOS 27 does not seem
# to clear them out of the menu bar. Running it each minute overnight froze
# MenuBarAgent on unlock. So skip it while the screen is locked, and otherwise
# ask at most every 5 minutes.
check_file=${state_file%.state}.last-check
check_every=290 # seconds, just under 5 minutes because launchd runs drift

screen_locked () {
  if [[ -n ${STRETCHLY_SYNC_LOCKED:-} ]]; then
    [[ $STRETCHLY_SYNC_LOCKED == true ]]
  else
    /usr/sbin/ioreg -n Root -d1 | /usr/bin/grep -qE '"(IOConsoleLocked|CGSSessionScreenIsLocked)" ?= ?Yes'
  fi
}

if [[ $should_pause == false && $on_break == false ]]; then
  if [[ -n ${STRETCHLY_SYNC_FOCUS:-} ]]; then
    focus=$STRETCHLY_SYNC_FOCUS
  else
    # Leaving early keeps whatever state Stretchly is already in.
    if screen_locked; then
      exit 0
    fi
    now=$(date +%s)
    last=$(/bin/cat "$check_file" 2>/dev/null || true)
    if [[ $last == <-> ]] && (( now >= last && now - last < check_every )); then
      exit 0
    fi
    # Record the attempt first, so a failing Shortcut is not retried each minute.
    print -r -- "$now" > "$check_file"
    focus_dir=$(/usr/bin/mktemp -d)
    trap '/bin/rm -rf "$focus_dir"' EXIT
    if ! /usr/bin/perl -e 'alarm 20; exec @ARGV' "$shortcuts_bin" run "Stretchly Current Focus" --output-path "$focus_dir/focus.txt"; then
      print -u2 -- "Could not read active Focus; will retry in 5 minutes."
      exit 1
    fi
    focus=$(/bin/cat "$focus_dir/focus.txt" 2>/dev/null || true)
  fi
  if [[ -n $focus && $focus != 0 ]]; then
    should_pause=true
  fi
fi

# A command may become the main app when Stretchly is closed.
# Detach it so this scheduled helper can finish and run again.
send_command () {
  if [[ -n ${STRETCHLY_SYNC_BIN:-} ]]; then
    "$stretchly_bin" "$1"
  else
    # LaunchServices keeps the app independent of this short-lived helper.
    /usr/bin/open -g -a /Applications/Stretchly.app
    /usr/bin/open -g -n -a /Applications/Stretchly.app --args "$1"
  fi
}
previous=$(cat "$state_file" 2>/dev/null || true)
# Reapply on every run that should pause: Stretchly loses its pause on restart,
# but this helper's state file survives. Never use that file to skip pausing.
if [[ $should_pause == true ]]; then
  send_command pause
  print -r -- paused > "$state_file"
elif [[ $previous == paused ]]; then
  send_command resume
  print -r -- active > "$state_file"
fi
