#!/usr/bin/env bash

unset SSH_AUTH_SOCK
if [[ " $* " != *" --age-plugin=identity-v1 "* && " $* " != *" --age-plugin identity-v1 "* ]]; then
  exec "@age_plugin_yubikey@" "$@"
fi

nid_file="$(mktemp)"
watcher_pid=""

# shellcheck disable=SC2329
cleanup() {
  if [[ -n "$watcher_pid" ]]; then
    kill "$watcher_pid" 2>/dev/null || true
    wait "$watcher_pid" 2>/dev/null || true
  fi
  if [[ -s "$nid_file" ]]; then
    timeout 2 gdbus call --session \
      --dest org.freedesktop.Notifications \
      --object-path /org/freedesktop/Notifications \
      --method org.freedesktop.Notifications.CloseNotification \
      "$(<"$nid_file")" >/dev/null 2>&1 || true
  fi
  rm -f "$nid_file"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

(
  sleep 0.4
  while pgrep -u "$UID" pinentry >/dev/null 2>&1; do
    while pgrep -u "$UID" pinentry >/dev/null 2>&1; do
      sleep 0.1
    done
    sleep 0.4
  done
  trap "" TERM
  out="$(timeout 2 gdbus call --session \
    --dest org.freedesktop.Notifications \
    --object-path /org/freedesktop/Notifications \
    --method org.freedesktop.Notifications.Notify \
    "yubikey-touch-detector" 0 "" \
    "YubiKey is waiting for a touch" \
    "Touch your YubiKey to continue (piv)." \
    "[]" '{"urgency": <byte 1>, "transient": <true>}' 0 2>/dev/null || true)"
  if [[ "$out" =~ ([0-9]+), ]]; then
    printf '%s' "${BASH_REMATCH[1]}" > "$nid_file"
  fi
) </dev/null >/dev/null 2>&1 &
watcher_pid=$!

rc=0
"@age_plugin_yubikey@" "$@" || rc=$?
exit "$rc"
