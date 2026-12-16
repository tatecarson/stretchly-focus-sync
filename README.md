# stretchly-focus-sync

Pauses [Stretchly](https://hovancik.net/stretchly/) while a macOS Focus is on, or at times you set, and resumes it afterward.

It keeps break reminders from interrupting a class or a meeting. This is a personal script and has no connection to the Stretchly project.

## If your menu bar freezes on macOS 27

You may be here because `MenuBarAgent` hangs when you unlock your Mac. An earlier version of this script caused that on mine.

It ran `shortcuts run` once a minute to read the current Focus. On macOS 27.0, every run starts a Live Activity in the menu bar. In one hour overnight I counted 60 runs, and `MenuBarAgent` logged 4,320 new scenes for them. I found no log entry showing it remove any. When I unlocked, the widget renderer logged 19,380 view updates within a minute. Both processes had grown past 5 GB.

To see if you have the same problem, check the memory use of both:

```sh
footprint -p MenuBarAgent | grep phys
footprint -p WidgetRenderer_Activities | grep phys
```

Then look for Live Activities starting on a regular beat. Type the full path, because `log` is a builtin in zsh.

```sh
/usr/bin/log show --last 1h --predicate 'process == "liveactivitiesd" AND eventMessage BEGINSWITH "Activity started:"'
```

If you see one a minute, something is probably running a Shortcut on a timer. Stop that job, then run `killall MenuBarAgent WidgetRenderer_Activities` to get the memory back. macOS restarts both when it needs them.

This version runs the Shortcut far less. It skips it during your scheduled times, while the screen is locked, and for five minutes after each check. I made that change on December 16, 2026 and haven't yet run it through a normal work week.

## What you need

- macOS with Stretchly in `/Applications`
- A Shortcut named `Stretchly Current Focus` that outputs the name of the current Focus, or nothing when no Focus is on

To make the Shortcut, add the "Get Current Focus" action and follow it with "Stop and Output". Check it before you go on:

```sh
shortcuts run "Stretchly Current Focus" --output-path /tmp/focus.txt; cat /tmp/focus.txt
```

With Do Not Disturb on, that prints `Do Not Disturb`.

## Install

```sh
git clone https://github.com/tatecarson/stretchly-focus-sync.git
cd stretchly-focus-sync
./install.sh
```

The installer creates `~/.config/stretchly-focus-sync/schedule.conf` and loads a LaunchAgent that runs the script from this folder every 60 seconds. If you move the folder, run `install.sh` again.

## Set your times

Edit `~/.config/stretchly-focus-sync/schedule.conf`. It stays outside the repo so you don't publish your week by accident. Changes apply on the next run, so there is nothing to reload.

```sh
resume_on=2030-01-07

pause_times=(
  "12345 1200-1300"
  "1234567 2200-0600"
)
```

Each entry is a set of days, then a start and end in 24-hour time. Monday is 1 and Sunday is 7. An end earlier than the start runs past midnight.

`resume_on` is for vacations. Nothing pauses Stretchly before that date, not even a Focus. Set it to `0` if you don't want it.

Outside your scheduled times, the script checks Focus at most every five minutes, so Stretchly can be that late to notice a change.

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
