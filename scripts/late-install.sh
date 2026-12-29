#!/bin/bash
# Runs inside the INSTALLER TARGET, never on a development workstation.
set -euo pipefail
umask 077
base=${1:?Missing pinned repository URL}
if [[ ! $base =~ ^https://raw\.githubusercontent\.com/peedy2495/myVPS/([0-9a-f]{40})$ ]]; then
    echo 'Refusing an unpinned or unexpected repository URL.' >&2
    exit 1
fi
revision=${BASH_REMATCH[1]}
# shellcheck source=/dev/null
. /etc/os-release
[[ $ID == debian && ${VERSION_CODENAME:-} == trixie && $EUID == 0 ]]
work=$(mktemp -d /run/vps-install/source.XXXXXX)
trap 'rm -rf "$work"' EXIT
curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' \
    --tlsv1.2 --retry 3 "https://codeload.github.com/peedy2495/myVPS/tar.gz/$revision" \
    -o "$work/source.tar.gz"
tar --extract --gzip --file "$work/source.tar.gz" --directory "$work" --no-same-owner
bash "$work/myVPS-$revision/scripts/configure-target.sh"
install -d -m 0755 /usr/local/share/vps-install
printf '%s\n' "$revision" > /usr/local/share/vps-install/revision
echo 'VPS configuration complete. Power off and start from disk using the 1blu panel.'
