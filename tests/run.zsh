#!/bin/zsh
# Runs the script against stubs. It never touches Stretchly or Shortcuts.
set -u
script=${0:A:h:h}/class-focus-sync.zsh
tmp=$(mktemp -d)
trap '/bin/rm -rf "${tmp:?}"' EXIT
failed=0

print -r -- '#!/bin/sh
echo "$1" >> "$STUB/commands"' > "$tmp/stretchly"
print -r -- '#!/bin/sh
echo run >> "$STUB/runs"
[ "$STUB_FOCUS" = FAIL ] && exit 1
printf "%s" "$STUB_FOCUS" > "$4"' > "$tmp/shortcuts"
chmod +x "$tmp/stretchly" "$tmp/shortcuts"

cat > "$tmp/plain.conf" <<'C'
pause_times=("12345 1200-1300" "1234567 2200-0600" "24 1500-1545")
C
cat > "$tmp/friday.conf" <<'C'
pause_times=("5 2300-0100")
C
cat > "$tmp/break.conf" <<'C'
resume_on=2030-01-07
pause_times=("12345 1200-1300" "1234567 2200-0600")
C
print -r -- 'pause_times=("mon 12-1")' > "$tmp/bad.conf"

# check NAME CONFIG DATE DAY HHMM LOCKED BEFORE AGE FOCUS -- RUNS COMMAND AFTER
# AGE is seconds since the last Focus check, or - for never.
check () {
  local dir=$(mktemp -d "$tmp/case.XXXXXX") runs=0 cmd=- after
  print -r -- "$7" > "$dir/s.state"
  [[ $8 != - ]] && print -- $(( $(date +%s) - $8 )) > "$dir/s.last-check"
  env STUB=$dir STUB_FOCUS=$9 STRETCHLY_SYNC_CONFIG=$tmp/$2.conf \
    STRETCHLY_SYNC_STATE=$dir/s.state STRETCHLY_SYNC_BIN=$tmp/stretchly \
    STRETCHLY_SYNC_SHORTCUTS=$tmp/shortcuts STRETCHLY_SYNC_DATE=$3 \
    STRETCHLY_SYNC_WEEKDAY=$4 STRETCHLY_SYNC_HHMM=$5 STRETCHLY_SYNC_LOCKED=$6 \
    /bin/zsh "$script" 2>/dev/null
  [[ -e $dir/runs ]] && runs=$(grep -c run "$dir/runs")
  [[ -e $dir/commands ]] && cmd=$(<"$dir/commands")
  after=$(<"$dir/s.state")
  if [[ "$runs $cmd $after" == "${11} ${12} ${13}" ]]; then
    print -- "ok    $1"
  else
    print -- "FAIL  $1: got '$runs $cmd $after', wanted '${11} ${12} ${13}'"
    failed=1
  fi
}

#     name                               config  date     d hhmm locked before age  focus    runs cmd after
check "scheduled time"                   plain   20300108 2 1230 false  active -    ""    -- 0 pause  paused
check "scheduled time, start minute"     plain   20300108 2 1200 false  active -    ""    -- 0 pause  paused
check "scheduled time, end minute"       plain   20300108 2 1300 false  paused -    ""    -- 1 resume active
check "wrong day for that time"          plain   20300112 6 1230 false  active -    ""    -- 1 -      active
check "overnight, evening"               plain   20300108 2 2330 false  active -    ""    -- 0 pause  paused
check "overnight, morning, locked"       plain   20300108 2 0300 true   paused -    ""    -- 0 pause  paused
check "Friday night, before midnight"    friday  20300111 5 2330 false  active -    ""    -- 0 pause  paused
check "Friday night, after midnight"     friday  20300112 6 0030 false  active -    ""    -- 0 pause  paused
check "Friday, just after midnight"      friday  20300111 5 0030 false  active -    ""    -- 1 -      active
check "locked outside the schedule"      plain   20300108 2 0800 true   paused -    ""    -- 0 -      paused
check "unlocked, Focus off"              plain   20300108 2 0800 false  paused 9999 ""    -- 1 resume active
check "Focus on"                         plain   20300108 2 0800 false  active 301  Work  -- 1 pause  paused
check "Focus checked a minute ago"       plain   20300108 2 0800 false  active 60   Work  -- 0 -      active
check "last check is in the future"      plain   20300108 2 0800 false  active -500 ""    -- 1 -      active
check "Shortcut fails"                   plain   20300108 2 0800 false  active 301  FAIL  -- 1 -      active
check "break, scheduled time"            break   20300104 5 1230 false  paused -    ""    -- 1 resume active
check "break, Focus on"                  break   20300104 5 0800 false  active -    Work  -- 1 pause  paused
check "break, Focus on, scheduled time"  break   20300104 5 1230 false  active -    Work  -- 1 pause  paused
check "break, overnight, locked"         break   20300104 5 0300 true   active -    ""    -- 0 -      active
check "first day back, midnight"         break   20300107 1 0000 true   active -    ""    -- 0 pause  paused
check "first day back, scheduled time"   break   20300107 1 1230 false  active -    ""    -- 0 pause  paused
check "no settings file, Focus on"       missing 20300108 2 1230 false  active -    Work  -- 1 pause  paused
check "bad settings change nothing"      bad     20300108 2 1230 false  active -    Work  -- 0 -      active

exit $failed
