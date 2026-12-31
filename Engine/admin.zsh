#!/bin/zsh -f
# This script and the two installation files are passed as a single snapshot
# to macOS. No scheduled code is run from user-writable folders.
set -eu
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
umask 022
readonly base='/Library/Application Support/Site Hours'
readonly label=app.sitehours.scheduler
readonly plist="/Library/LaunchDaemons/$label.plist"
readonly target="system/$label"
readonly hosts=/private/etc/hosts
[[ $EUID == 0 ]] || exit 77

existing=no
if [[ -e "$base" || -h "$base" || -e "$plist" || -h "$plist" ]]; then
  [[ -d "$base" && ! -h "$base" && ! -h "$plist" && -f "$base/$label.plist" &&
     $(stat -f '%u:%Lp' "$base") == 0:700 &&
     -f "$base/hosts.before-install" ]] || {
    print -u2 "Unknown installation. No files changed."; exit 1
  }
  existing=yes
elif launchctl print "$target" >/dev/null 2>&1; then
  print -u2 "Unexpected service with the same name."; exit 1
fi

stop_schedule() {
  if launchctl print "$target" >/dev/null 2>&1; then
    launchctl bootout "$target"
  fi
}

read_settings() {
  unset SITE_HOURS_CONFIG
  local saved
  if saved=$(/usr/bin/plutil -extract EnvironmentVariables.SITE_HOURS_CONFIG raw -o - "$1" 2>/dev/null); then
    export SITE_HOURS_CONFIG="$saved"
  fi
}

restore_previous() {
  set +e
  stop_schedule
  if [[ $existing == yes ]]; then
    /bin/mv -f "$base/schedule.previous" "$base/schedule.pl"
    /bin/mv -f "$base/launch.previous" "$base/$label.plist"
    /usr/bin/install -o root -g wheel -m 644 "$base/$label.plist" "$plist"
    launchctl bootstrap system "$plist"
  else
    /bin/rm -f -- "$plist"
    /usr/bin/perl -T "$base/schedule.pl" remove
  fi
}

case "$1" in
  install)
    [[ $# == 3 && -f "$hosts" && ! -h "$hosts" ]] || exit 64
    if [[ $existing == no ]]; then mkdir -m 700 "$base"; fi
    print -r -- "$2" > "$base/schedule.new"
    print -r -- "$3" > "$base/launch.new"
    /usr/bin/perl -T -c "$base/schedule.new"
    /usr/bin/plutil -lint -s "$base/launch.new"
    read_settings "$base/launch.new"
    /usr/bin/perl -T "$base/schedule.new" check
    if [[ ! -e "$base/hosts.before-install" ]]; then
      /bin/cp -p "$hosts" "$base/hosts.before-install"
      /usr/bin/cmp -s "$hosts" "$base/hosts.before-install"
    fi
    if [[ $existing == yes ]]; then
      /bin/cp -p "$base/schedule.pl" "$base/schedule.previous"
      /bin/cp -p "$base/$label.plist" "$base/launch.previous"
    fi
    stop_schedule
    trap 'restore_previous' EXIT
    /bin/mv -f "$base/schedule.new" "$base/schedule.pl"
    /bin/mv -f "$base/launch.new" "$base/$label.plist"
    /usr/bin/install -o root -g wheel -m 644 "$base/$label.plist" "$plist"
    launchctl bootstrap system "$plist"
    launchctl print "$target" >/dev/null
    /usr/bin/perl -T "$base/schedule.pl" apply
    trap - EXIT
    /bin/rm -f -- "$base/schedule.previous" "$base/launch.previous"
    print "The schedule is installed." ;;
  remove)
    [[ $existing == yes ]] || { print -u2 "No installation found."; exit 1; }
    stop_schedule
    if [[ -f "$base/schedule.pl" ]]; then
      /usr/bin/perl -T "$base/schedule.pl" remove
    fi
    /bin/rm -f -- "$plist"
    /bin/rm -f -- "$base/schedule.pl" "$base/$label.plist" "$base/schedule.lock" \
      "$base/last-error.log" "$base/hosts.before-install" "$base/schedule.previous" \
      "$base/launch.previous" "$base/schedule.new" "$base/launch.new"
    /bin/rmdir "$base"
    print "Schedule removed. The original permanent rules remain in place." ;;
  *) exit 64 ;;
esac
