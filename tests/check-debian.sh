#!/bin/bash
# Only run inside the disposable tests/Dockerfile container.
set -euo pipefail
cd /src
# Remmina can send a trailing newline as Enter. Check the exact clipboard bytes
# and keep both documented installation paths pinned to the same revision.
url=$(<docs/INSTALL-URL.txt)
[[ $url =~ ^https://raw\.githubusercontent\.com/peedy2495/myVPS/([0-9a-f]{40})/preseed\.cfg$ ]]
revision=${BASH_REMATCH[1]}
printf '%s' "$url" | cmp - docs/INSTALL-URL.txt
grep -Fxq "$url" README.md
grep -Fq "$revision" docs/REVIEW.md
sh scripts/install-command.sh "$revision" | cmp - docs/INSTALL-BOOT.txt
# Reproduce the permissions of GitHub's source archive in this disposable copy.
chmod -R g+w rootfs
parents=(/ /etc /usr /usr/local /etc/ssh /etc/audit /etc/audit/rules.d /etc/logrotate.d)
stat -c '%u:%g %a %n' "${parents[@]}" > /tmp/parent-modes
bash scripts/configure-target.sh
stat -c '%u:%g %a %n' "${parents[@]}" | cmp - /tmp/parent-modes
while IFS= read -r -d '' source; do
    target=${source#rootfs}
    case "$target" in
        /usr/local/sbin/vps-*) mode=755 ;;
        /etc/audit/rules.d/*) mode=640 ;;
        *) mode=644 ;;
    esac
    test "$(stat -c '%u:%g %a' "$target")" = "0:0 $mode"
    cmp "$source" "$target"
done < <(find rootfs -type f -print0)
logrotate --debug --state /dev/null /etc/logrotate.conf > /tmp/rotation-check 2>&1 || {
    cat /tmp/rotation-check >&2
    exit 1
}
grep -q 'reading config file vps-local' /tmp/rotation-check
test "$(readlink /etc/systemd/journald.conf.d/syslog.conf)" = /dev/null
test "$(systemd-analyze cat-config systemd/journald.conf | grep '^ForwardToSyslog=')" = ForwardToSyslog=no
/usr/lib/systemd/systemd-sysctl --cat-config | grep -Fx 'net.ipv6.conf.*.accept_redirects = 0'
shellcheck scripts/*.sh rootfs/usr/local/sbin/vps-configure-mail tests/check-debian.sh
python3 -B -m unittest discover -s tests -p 'test_*.py' -v
debconf-set-selections --checkonly preseed.cfg
debconf-set-selections preseed.cfg
test "$(printf 'GET debian-installer/exit/halt\n' | debconf-communicate 2>/dev/null)" = '0 false'
test "$(printf 'GET debian-installer/exit/poweroff\n' | debconf-communicate 2>/dev/null)" = '0 true'
test "$(printf 'GET msmtp/apparmor\n' | debconf-communicate 2>/dev/null)" = '0 true'
sshd -t
sshd -T > /tmp/sshd-effective
grep -qx 'port 22822' /tmp/sshd-effective
grep -qx 'permitrootlogin no' /tmp/sshd-effective
grep -qx 'passwordauthentication no' /tmp/sshd-effective
grep -qx 'authenticationmethods publickey' /tmp/sshd-effective
grep -qx 'allowusers sysadmin' /tmp/sshd-effective
nft --check --file /etc/nftables.conf
apt-config dump > /tmp/apt-effective
grep -q 'Unattended-Upgrade::Automatic-Reboot "false"' /tmp/apt-effective
grep -q 'Unattended-Upgrade::Automatic-Reboot-WithUsers "false"' /tmp/apt-effective
perl -c /etc/needrestart/conf.d/90-vps.conf
test ! -e /etc/apparmor.d/disable/usr.bin.msmtp
python3 - <<'PY'
from pathlib import Path
import tomllib
for path in ('/etc/containers/storage.conf', '/etc/containers/containers.conf',
             '/srv/pangolin/.config/containers/storage.conf'):
    with open(path, 'rb') as stream:
        tomllib.load(stream)
assert Path('/var/lib/systemd/linger/pangolin').exists()
assert not Path('/etc/msmtp/zoho.conf').exists()
assert 'group=su-admin root_only' in Path('/etc/pam.d/su').read_text()
assert Path('/home/sysadmin/.ssh/authorized_keys').stat().st_mode & 0o777 == 0o600
assert Path('/etc/msmtp').stat().st_mode & 0o777 == 0o700
PY
systemd-analyze verify /etc/systemd/system/vps-restart-notify.service \
    /etc/systemd/system/vps-restart-notify.timer /etc/systemd/system/tmp.mount
apparmor_parser -Q -T /etc/apparmor.d/usr.bin.msmtp
printf '%s\n' 'fixture p"ass\word' | /usr/local/sbin/vps-write-mail-config
test "$(stat -c '%a' /etc/msmtp/zoho.conf)" = '600'
msmtp --pretend fixture@example.invalid > /tmp/msmtp-pretend
grep -q 'password = \*' /tmp/msmtp-pretend
rm /etc/msmtp/zoho.conf
echo 'Debian configuration checks passed.'
