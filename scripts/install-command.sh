#!/bin/sh
# Print only. Never boot or modify a disk.
set -eu
revision=${1:-$(git rev-parse HEAD)}
case "$revision" in *[!0-9a-f]*|'') echo 'Expected a full lowercase Git SHA.' >&2; exit 1 ;; esac
[ "${#revision}" -eq 40 ] || { echo 'Expected a full 40-character Git SHA.' >&2; exit 1; }
printf '%s\n' "auto=true priority=high locale=de_DE.UTF-8 keymap=de netcfg/disable_autoconfig=true hostname=vps domain=butzies.de preseed/url=https://raw.githubusercontent.com/peedy2495/myVPS/$revision/preseed.cfg"
