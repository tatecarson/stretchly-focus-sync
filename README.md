# stretchly-focus-sync

Syncs [Stretchly](https://hovancik.net/stretchly/) with Do Not Disturb on a Mac, so break reminders don't go off during my meetings.

Pausing Stretchly from its own menu is more cumbersome than turning on Do Not Disturb, and Do Not Disturb silences everything else at the same time. With this running, I turn on Do Not Disturb and Stretchly pauses too. When I turn it off, Stretchly resumes. Any other Focus works the same way.

You can also give it regular times to pause, like a weekly class.

This is a personal script and has no connection to the Stretchly project.

## What you need

- macOS with Stretchly in `/Applications`
- A Shortcut named `Stretchly Current Focus` that outputs the name of the current Focus, or nothing when no Focus is on

To make the Shortcut, add the "Get Current Focus" action and follow it with "Stop and Output". Turn on Do Not Disturb and check it:

```sh
shortcuts run "Stretchly Current Focus" --output-path /tmp/focus.txt; cat /tmp/focus.txt
```

That should print `Do Not Disturb`.

## Install

```sh
git clone https://github.com/tatecarson/stretchly-focus-sync.git
cd stretchly-focus-sync
./install.sh
```

The installer creates a settings file and loads a LaunchAgent that runs the script from this folder every minute. If you move the folder, run `install.sh` again.

The script checks Do Not Disturb at most every five minutes, so Stretchly can take that long to catch up. It doesn't check while the screen is locked.

## Set regular times

This part is optional. Edit `~/.config/stretchly-focus-sync/schedule.conf`. The script reads it on every run, so there is nothing to reload.

```sh
resume_on=2030-01-07

pause_times=(
  "12345 1200-1300"
  "1234567 2200-0600"
)
```

Each entry is a set of days, then a start and end in 24-hour time. Monday is 1 and Sunday is 7. An end earlier than the start runs past midnight. For no regular times, use `pause_times=()`.

`resume_on` is for vacations. Before that date the script ignores `pause_times`, but Do Not Disturb still pauses Stretchly. Set it to `0` if you don't want it.

## Test

```sh
./tests/run.zsh
```

The tests use stubs, so they won't touch Stretchly or run your Shortcut.

## Uninstall

```sh
launchctl bootout gui/$(id -u)/net.hovancik.stretchly.class-focus-sync
rm ~/Library/LaunchAgents/net.hovancik.stretchly.class-focus-sync.plist
```

Errors go to `~/Library/Logs/Stretchly/class-focus-sync.log`.
