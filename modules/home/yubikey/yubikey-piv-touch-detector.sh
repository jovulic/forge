#!/usr/bin/env bash

poll_interval="${YUBIKEY_PIV_POLL_INTERVAL:-1}"
# Number of consecutive polls without pinentry before showing the toast.
threshold="${YUBIKEY_PIV_POLL_THRESHOLD:-2}"

nid=""
streak=0

close_notification() {
  if [[ -n "$nid" ]]; then
    timeout 2 gdbus call --session \
      --dest org.freedesktop.Notifications \
      --object-path /org/freedesktop/Notifications \
      --method org.freedesktop.Notifications.CloseNotification \
      "$nid" >/dev/null 2>&1 || true
    nid=""
  fi
}

# shellcheck disable=SC2329
cleanup() {
  close_notification
}
trap cleanup EXIT
trap 'exit 0' INT TERM

while true; do
  if pgrep -u "$UID" -f '^([^ ]*/)?age-plugin-yubikey .*--age-plugin[= ]identity-v1' >/dev/null 2>&1 \
    && ! pgrep -u "$UID" pinentry >/dev/null 2>&1; then
    streak=$((streak + 1))
    if (( streak >= threshold )) && [[ -z "$nid" ]]; then
      out="$(timeout 2 gdbus call --session \
        --dest org.freedesktop.Notifications \
        --object-path /org/freedesktop/Notifications \
        --method org.freedesktop.Notifications.Notify \
        "yubikey-touch-detector" 0 "" \
        "YubiKey is waiting for a touch" \
        "Touch your YubiKey to continue (piv)." \
        "[]" '{"urgency": <byte 1>, "transient": <true>}' 0 2>/dev/null || true)"
      if [[ "$out" =~ ([0-9]+), ]]; then
        nid="${BASH_REMATCH[1]}"
      fi
    fi
  else
    streak=0
    close_notification
  fi
  sleep "$poll_interval"
done
