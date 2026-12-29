#!/bin/bash
# Run only inside a fresh Debian Installer target (or a disposable test container).
set -euo pipefail
umask 077
[[ $EUID == 0 ]] || { echo 'Root inside the installer target is required.' >&2; exit 1; }
# shellcheck source=/dev/null
. /etc/os-release
[[ $ID == debian && ${VERSION_CODENAME:-} == trixie ]] || exit 1
source_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
getent passwd sysadmin >/dev/null
for account in root sysadmin; do
    password_field=$(getent shadow "$account" | cut -d: -f2)
    [[ $password_field == \$* ]] || {
        echo "$account must have a password set interactively before configuration." >&2
        exit 1
    }
done
unset password_field

# Refuse to create an inaccessible host if no key is supported by this OpenSSH.
supported=0
shopt -s nullglob
keys=("$source_dir"/ssh/*.pub)
for key in "${keys[@]}"; do
    if ssh-keygen -l -f "$key" >/dev/null 2>&1; then
        supported=$((supported + 1))
    else
        echo "Public key type not supported by this OpenSSH: $(basename "$key")" >&2
    fi
done
(( supported > 0 )) || { echo 'No supported public key found.' >&2; exit 1; }

# partman expands its final LV. A temporary, empty LV receives that surplus;
# release exactly that LV to leave genuinely free VG extents, not a larger /srv.
if [[ -b /dev/vg_vps/reserve ]]; then
    reserve_source=$(findmnt --noheadings --raw --mountpoint /reserve --output SOURCE)
    [[ $(readlink -f -- "$reserve_source") == $(readlink -f /dev/vg_vps/reserve) ]] || {
        echo 'Unexpected reserve mount; refusing to remove a logical volume.' >&2
        exit 1
    }
    umount -- /reserve
    python3 - <<'PY'
from pathlib import Path
path = Path('/etc/fstab')
path.write_text('\n'.join(line for line in path.read_text().splitlines()
                          if not (len(line.split()) >= 2 and line.split()[1] == '/reserve')) + '\n')
PY
    # The installer chroot cannot reliably receive the target LVM udev cookies.
    # Kernel/metadata changes are synchronous; do not wait on target udev rules.
    lvremove --yes --noudevsync /dev/vg_vps/reserve
    rmdir /reserve
fi

# GitHub tarballs contain group-writable files and directories. Install only
# individual files, never archive metadata on /, /etc or package directories.
(
    cd "$source_dir/rootfs"
    find . -type f -print0 | while IFS= read -r -d '' file; do
        case "$file" in
            ./usr/local/sbin/vps-*) mode=0755 ;;
            ./etc/audit/rules.d/*) mode=0640 ;;
            *) mode=0644 ;;
        esac
        install -D -o root -g root -m "$mode" -- "$file" "/${file#./}"
    done
)
# Debian's syslog.conf sorts after 90-vps.conf and would re-enable forwarding.
syslog_override=/etc/systemd/journald.conf.d/syslog.conf
if [[ $(readlink "$syslog_override" || true) != /dev/null ]]; then
    ln -sT /dev/null "$syslog_override"
fi
install -d -m 0700 -o root -g root /etc/msmtp
ln -sfn /etc/msmtp/zoho.conf /etc/msmtprc
install -d -m 0700 -o sysadmin -g sysadmin /home/sysadmin/.ssh
cat "${keys[@]}" > /home/sysadmin/.ssh/authorized_keys
chown sysadmin:sysadmin /home/sysadmin/.ssh/authorized_keys
chmod 0600 /home/sysadmin/.ssh/authorized_keys
chmod 0750 /home/sysadmin

groupadd --force su-admin
usermod -aG su-admin sysadmin
# root is exempted by pam_rootok; all other callers of su to UID 0 need this group.
if ! grep -q '^auth required pam_wheel.so use_uid group=su-admin root_only$' /etc/pam.d/su; then
    sed -i '/^@include common-auth/i auth required pam_wheel.so use_uid group=su-admin root_only' /etc/pam.d/su
fi
grep -q '^auth required pam_wheel.so use_uid group=su-admin root_only$' /etc/pam.d/su
if getent group sudo >/dev/null; then
    gpasswd -d sysadmin sudo >/dev/null 2>&1 || true
fi
if dpkg-query -W -f='${Status}' sudo 2>/dev/null | grep -q 'install ok installed'; then
    DEBIAN_FRONTEND=noninteractive apt-get --yes purge sudo
fi

if ! id pangolin >/dev/null 2>&1; then
    useradd --create-home --home-dir /srv/pangolin --shell /usr/sbin/nologin --user-group pangolin
fi
passwd -l pangolin >/dev/null
chmod 0750 /srv/pangolin
python3 - <<'PY'
from pathlib import Path
for name in ('subuid', 'subgid'):
    path = Path('/etc') / name
    text = path.read_text() if path.exists() else ''
    entries = [line.split(':') for line in text.splitlines() if line and not line.startswith('#')]
    if not any(row[0] == 'pangolin' for row in entries):
        start = max([100000] + [int(row[1]) + int(row[2]) for row in entries])
        with path.open('a') as stream:
            if text and not text.endswith('\n'):
                stream.write('\n')
            stream.write(f'pangolin:{start}:65536\n')
PY
pangolin_uid=$(id -u pangolin)
install -d -m 0700 -o pangolin -g pangolin \
    /srv/pangolin/.config/containers/systemd /srv/pangolin/storage /srv/pangolin/data
cat > /srv/pangolin/.config/containers/storage.conf <<EOF
[storage]
driver = "overlay"
runroot = "/run/user/$pangolin_uid/containers"
graphroot = "/srv/pangolin/storage"
[storage.options.overlay]
mount_program = "/usr/bin/fuse-overlayfs"
EOF
chown -R pangolin:pangolin /srv/pangolin/.config
chmod 0600 /srv/pangolin/.config/containers/storage.conf
install -d -m 0700 /srv/containers/storage
cat > /etc/containers/storage.conf <<'EOF'
[storage]
driver = "overlay"
runroot = "/run/containers/storage"
graphroot = "/srv/containers/storage"
EOF
install -d -m 0755 /var/lib/systemd/linger
touch /var/lib/systemd/linger/pangolin
install -d -m 0755 "/etc/systemd/system/user@$pangolin_uid.service.d"
cat > "/etc/systemd/system/user@$pangolin_uid.service.d/10-pangolin.conf" <<'EOF'
[Unit]
Requires=nftables.service
After=nftables.service
RequiresMountsFor=/srv
EOF
install -d -m 0755 /etc/modules-load.d
printf 'wireguard\ntun\n' > /etc/modules-load.d/90-pangolin.conf

python3 - <<'PY'
from pathlib import Path
fstab = Path('/etc/fstab')
lines = []
for line in fstab.read_text().splitlines():
    fields = line.split()
    if len(fields) >= 4 and not line.lstrip().startswith('#'):
        mount = fields[1]
        extra = []
        if mount in ('/var', '/srv'):
            extra = ['nodev', 'nosuid']
        elif mount in ('/boot', '/var/log', '/var/log/audit', '/var/tmp'):
            extra = ['nodev', 'nosuid', 'noexec']
        if extra:
            fields[3] = ','.join(dict.fromkeys(fields[3].split(',') + extra))
            line = '\t'.join(fields)
    lines.append(line)
fstab.write_text('\n'.join(lines) + '\n')
audit = Path('/etc/audit/auditd.conf')
settings = {
    'max_log_file': '32', 'num_logs': '8', 'max_log_file_action': 'ROTATE',
    'space_left': '256', 'space_left_action': 'SYSLOG',
    'admin_space_left': '128', 'admin_space_left_action': 'SYSLOG',
    'disk_full_action': 'SYSLOG', 'disk_error_action': 'SYSLOG',
}
output = []
for line in audit.read_text().splitlines():
    key = line.split('=', 1)[0].strip()
    if key in settings:
        output.append(f'{key} = {settings.pop(key)}')
    else:
        output.append(line)
output += [f'{key} = {value}' for key, value in settings.items()]
audit.write_text('\n'.join(output) + '\n')
PY

install -d -m 0755 /var/log/journal
printf 'vps\n' > /etc/hostname
# Preserve the resolver and the manually configured network from the installer.
if grep -q '^127\.0\.1\.1[[:space:]]' /etc/hosts; then
    sed -i 's/^127\.0\.1\.1[[:space:]].*/127.0.1.1 vps.butzies.de vps/' /etc/hosts
else
    printf '127.0.1.1 vps.butzies.de vps\n' >> /etc/hosts
fi
install -d -m 0755 /run/sshd
sshd -t
systemctl enable nftables.service ssh.service auditd.service \
    systemd-timesyncd.service apt-daily.timer apt-daily-upgrade.timer \
    logrotate.timer tmp.mount vps-restart-notify.timer
if systemctl list-unit-files ssh.socket --no-legend 2>/dev/null | grep -q '^ssh.socket'; then
    systemctl disable ssh.socket
fi
echo 'Prepared Podman; no Pangolin images or containers have been installed.'
