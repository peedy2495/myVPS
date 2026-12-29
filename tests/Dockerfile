FROM debian:13
ENV DEBIAN_FRONTEND=noninteractive
RUN printf 'msmtp msmtp/apparmor boolean true\n' | debconf-set-selections \
    && apt-get update && apt-get install -y --no-install-recommends \
    openssh-server ca-certificates curl gnupg podman passt uidmap fuse-overlayfs \
    dbus-user-session slirp4netns nftables apparmor apparmor-utils auditd \
    audispd-plugins logrotate unattended-upgrades needrestart msmtp-mta bsd-mailx \
    python3 lvm2 systemd-timesyncd wireguard-tools shellcheck debconf-utils \
    && rm -rf /var/lib/apt/lists/*
COPY . /src
WORKDIR /src
RUN useradd -m -s /bin/bash sysadmin \
    && python3 -c 'import secrets,subprocess; p=secrets.token_urlsafe(32); subprocess.run(["chpasswd"],input="".join(f"{u}:{p}"+chr(10) for u in ("root","sysadmin")),text=True,check=True)' \
    && printf '/dev/test / ext4 defaults 0 1\n/dev/test2 /srv ext4 defaults 0 2\n/dev/test3 /var/log ext4 defaults 0 2\n' > /etc/fstab
CMD ["bash", "tests/check-debian.sh"]
