#!/bin/zsh
# Create your settings file if needed, then load the job for this user.
# Run it again after moving the repo.
set -eu

repo=${0:A:h}
label=net.hovancik.stretchly.class-focus-sync
domain=gui/$(id -u)
plist=$HOME/Library/LaunchAgents/$label.plist
config=$HOME/.config/stretchly-focus-sync/schedule.conf

mkdir -p "${config:h}" "${plist:h}" "$HOME/Library/Logs/Stretchly"
if [[ ! -e $config ]]; then
  cp "$repo/schedule.example.conf" "$config"
  print -- "Created $config. Edit it to set your own times."
fi

template=$(<"$repo/launchagent.plist.template")
template=${template//__REPO__/$repo}
print -r -- "${template//__HOME__/$HOME}" > "$plist"
plutil -lint -s "$plist"

# bootout returns before the job is gone, so wait for it.
launchctl bootout "$domain/$label" 2>/dev/null || true
for _ in {1..20}; do
  launchctl print "$domain/$label" >/dev/null 2>&1 || break
  sleep 0.25
done
launchctl bootstrap "$domain" "$plist"
print -- "Loaded $label."
