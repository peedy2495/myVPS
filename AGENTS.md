# Project rules

This repository contains a destructive Debian 13 installer for the single, empty
`/dev/vda` disk of vps.butzies.de. Never execute installation or host configuration
scripts on the development host. Use disposable containers and virtual machines.

- Public repository: never commit passwords, password hashes, SMTP credentials,
  private keys, installation logs, VM disks, or files from `pwds/`.
- Passwords are entered interactively in Debian Installer.
- Installations must use a pinned 40-character Git commit, not a moving branch.
- Pangolin is installed later. Prepare Podman, rootless service operation, storage,
  firewall and systemd only; do not download/start Pangolin images.
- Never enable automatic system reboots. Service restarts during package updates
  are permitted. The operator starts/restarts the VPS using the 1blu panel.
- Keep root access through `su -` restricted to sysadmin; no root SSH or sudo.
- Document actual checks and limitations; do not claim a VPS deployment was tested
  when only a local VM or container was tested.
