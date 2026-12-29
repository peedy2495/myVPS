# vps.butzies.de

Debian-13-Autoinstallation für einen 1blu Eco VPS mit 2 CPU-Kernen, 4 GB RAM
und einer leeren VirtIO-SSD `/dev/vda` mit 64 GB. Die Konfiguration bereitet
eine spätere Pangolin-Installation mit Podman und systemd vor.
`vps.butzies.de` ist der lokale Hostname des Servers. Für diesen Namen ist
kein öffentlicher DNS-Eintrag vorgesehen. Der SSH-Zugang erfolgt über die
statische IPv4-Adresse aus dem 1blu-Panel.

**Die Installation löscht `/dev/vda` vollständig. Nicht auf einem bestehenden
System ausführen.** Es werden keine Pangolin-Images geladen oder Container gestartet.

## Installation über Remmina und das 1blu-Bootmenü

1. Die [Debian-13-Netinst](https://www.debian.org/download.html) prüfen
   (Signatur und Prüfsumme), im 1blu-Panel einlegen und den VPS von der ISO starten.
2. In Remmina **Advanced options → Automated install** wählen und mit
   **Enter** starten. Die Bootzeile kann unverändert bleiben.
3. **Configure network manually** wählen. Statische IPv4-Adresse, Netzmaske
   bzw. Präfix, Gateway und DNS aus dem 1blu-Panel eintragen. Das Netzwerk
   muss bereits funktionieren, damit Debian die Konfiguration laden kann.
   Falls abgefragt, als Rechnernamen `vps` und als Domain `butzies.de` angeben.
4. In **Location of initial preconfiguration file** ausschließlich die
   [Preseed-URL](docs/INSTALL-URL.txt) einfügen. Das Feld erwartet die Adresse
   ohne `preseed/url=` und ohne zusätzliche Bootparameter.

```text
https://raw.githubusercontent.com/peedy2495/myVPS/728636adb0d614af1a932c65f50c06a7ab5c7c0a/preseed.cfg
```

**Vor Enter die vollständige URL prüfen.** Bei einem Tippfehler die Eingabe
korrigieren. Die URL legt den [geprüften Stand](docs/REVIEW.md) der Konfiguration
und aller Installationsskripte fest. Keine Adresse mit `main` verwenden.
Die anschließende Partitionierung löscht **`/dev/vda` ohne weitere Rückfrage**.

### URL mit Remmina einfügen

Unter Wayland kopiert dieser Befehl im lokalen Projektverzeichnis die Adresse
ohne abschließenden Zeilenumbruch in die Zwischenablage.

```sh
wl-copy < docs/INSTALL-URL.txt
```

Im Tastaturmenü von Remmina **Inhalt der Zwischenablage als Tastenschläge senden**
(*Send clipboard content as keystrokes*) wählen. Im URL-Dialog verwendet Debian
noch die US-Belegung.

**Wenn aus `/` ein `?` wird**, zuerst die Divisionstaste auf dem Ziffernblock
ausprobieren. Alternativ lokal unter **GNOME → Einstellungen → Tastatur →
Eingabequellen** Englisch (USA) hinzufügen, auswählen und die URL in das
geleerte Feld erneut einfügen. Vor dem Bestätigen besonders auf `https://`,
`peedy2495` und die Groß-/Kleinschreibung von `myVPS` achten.

### Passwörter und erster Start

1. Nach dem Laden der Preseed-Datei wechselt Debian auf Deutsch. Falls lokal
   auf US umgeschaltet wurde, vor der Passworteingabe wieder Deutsch wählen.
   Die Passwörter für `root` und `sysadmin` direkt im Installer eingeben und
   jeweils bestätigen. Beide müssen gesetzt sein. Sie bleiben außerhalb von Git.
2. Installation durchlaufen lassen. Bei einer Fehlermeldung die abschließende
   Konfiguration in der Installer-Konsole prüfen und den Fehler beheben.
3. Der Installer schaltet den VPS aus. Im 1blu-Panel die ISO auswerfen,
   die Festplatte als Bootmedium wählen und den VPS manuell starten.
4. Den SSH-Hostkey über die 1blu-Konsole vergleichen. Vom eigenen Rechner
   aus die Verbindung zur statischen IPv4-Adresse herstellen.

```bash
read -r -p 'IPv4 des VPS: ' vps_ip
ssh -p 22822 "sysadmin@$vps_ip"
```

Auf dem VPS als `sysadmin` zu root wechseln und den Mailversand einrichten.

```sh
su -
vps-configure-mail
```

`vps-configure-mail` fragt das Zoho-SMTP-/App-Passwort verdeckt ab und
sendet eine Testmail. Der Mailversand ist vorher noch nicht aktiv.

### Alternative bei automatischer Netzwerkkonfiguration

Falls Debian per DHCP eine Adresse übernimmt und die manuelle Einrichtung
überspringt, lässt sich die statische Eingabe über die Bootzeile erzwingen.
Im Hauptmenü **Install** markieren, bei BIOS **Tab** drücken, bei UEFI **e**
und die `linux`-Zeile bearbeiten. Die [Bootparameter](docs/INSTALL-BOOT.txt)
vor `---` einsetzen. Kernel und Initrd beibehalten. Mit **Enter** (BIOS)
oder **F10** (UEFI) starten. Die URL ist dabei schon enthalten.

| Einstellung | Menüweg über „Automated install“ |
|---|---|
| `auto=true`, `priority=critical` | Setzt der Menüeintrag. Beide Passwortdialoge erscheinen auch mit dieser Priorität. |
| `netcfg/disable_autoconfig=true` | Entfällt, wenn das Netz bereits manuell eingerichtet wurde. |
| `locale`, `keymap`, `hostname`, `domain` | Die Preseed-Datei enthält die Werte für Deutsch und `vps.butzies.de`. |
| `preseed/url` | Wird durch den URL-Dialog gesetzt. |

Für einen anderen geprüften Commit erzeugt `sh scripts/install-command.sh <Commit-SHA>`
die vollständige alternative Bootzeile mit `priority=high`. Ohne Argument
verwendet das Skript den lokalen Git-Stand `HEAD`, der noch unveröffentlicht sein kann.

## Speicheraufteilung

GPT, separate Dateisysteme und feste LVM-Größen. Angaben sind gerundete GiB;
der Debian-Installer rechnet in dezimalen MB, LVM rundet auf Extents.

| Dateisystem | Größe | Zweck |
|---|---:|---|
| BIOS-Bootpartition | 1 MB | GRUB auf BIOS mit GPT |
| EFI-Systempartition | 512 MiB | UEFI; wird für beide Bootvarianten reserviert |
| `/boot` | 1 GiB | Kernel und Bootloader |
| `/` | 10 GiB | Betriebssystem und kleine Admin-Benutzerverzeichnisse |
| `/var` | 6 GiB | Paketverwaltung, Cache, Spool und sonstiger Zustand |
| `/var/log` | 3 GiB | Journal und reguläre Logs |
| `/var/log/audit` | 1 GiB | Auditdaten |
| `/var/tmp` | 1 GiB | Persistente temporäre Dateien |
| Swap | 2 GiB | Speicherdruck abfedern, keine Hibernation |
| `/srv` | 28 GiB | Sämtliche Podman-Images, Layer, Volumes und Anwendungsdaten |
| Freie LVM-Reserve | 11,49 GiB auf dem VPS | Auf der kleineren Testplatte mit 64 GB waren es 7,10 GiB. |

Der Installer verwendet kurzzeitig ein zusätzliches, leeres Volume `/reserve`,
weil partman den Restplatz dem letzten Volume zuweist. Die Abschlusskonfiguration
hängt genau dieses Dateisystem aus, entfernt dessen fstab-Eintrag und gibt das
Volume frei. Es verbleibt kein `/reserve`-Mount und die Reserve liegt danach
als freie Extents in `vg_vps`.

`/tmp` ist zusätzlich ein auf 512 MiB begrenztes tmpfs. Nicht privilegierte
Containerdaten liegen in `/srv/pangolin`, ein vorbereiteter rootful Ersatzpfad
in `/srv/containers/storage`. Logs und Auditdaten haben `nodev,nosuid,noexec`,
`/srv` hat `nodev,nosuid`, bleibt aber ausführbar für Container-Images.

Das Journal ist auf 512 MiB und 14 Tage begrenzt, mit Rate-Limit und 1 GiB
freizuhaltendem Platz im Log-Dateisystem. Die Weiterleitung an einen zusätzlichen
Syslog-Dienst ist deaktiviert. Auditlogs rotieren mit bis zu acht
32-MiB-Dateien. Dateilog-Rotation ist keine harte Echtzeitgrenze; die separaten
Dateisysteme begrenzen die Auswirkungen zusätzlich. Anwendungsinterne Dateilogs
müssen beim späteren Deployment ebenfalls begrenzt werden.

## Zugriff und Firewall

- SSH: IPv4, TCP **22822**, nur `sysadmin`, ausschließlich Public Key.
- Kein Root-SSH, keine Passwort-/Keyboard-Interactive-Authentifizierung und kein sudo.
- `su -` zu root ist für nicht privilegierte Benutzer auf die Gruppe `su-admin`
  begrenzt; Mitglied ist `sysadmin`. Root-Login an der 1blu-Konsole bleibt möglich.
- Beide Public Keys aus `ssh/` werden übernommen. Nicht vom Debian-OpenSSH
  unterstützte Schlüsseltypen werden ignoriert. Der normale Ed25519-Key muss
  daher verfügbar bleiben; für den Hybrid-Key werden keine Fremdpakete installiert.
- nftables: Eingang und Forwarding standardmäßig gesperrt, Ausgang erlaubt;
  Loopback, bestehende Verbindungen sowie notwendiges ICMP/ICMPv6 erlaubt.
- Freigegeben sind TCP **80, 443, 22822** und UDP **51820, 21820**.
- Direkte Zugriffe auf interne Webports **8080/8443** bleiben gesperrt.

IPv4 wird im Installer konfiguriert. IPv6 wird nicht pauschal im Kernel deaktiviert,
aber es wird kein öffentliches IPv6-Netz eingerichtet und SSH lauscht nur auf IPv4.
Die Firewall regelt beide Protokollfamilien. Bei späterer IPv6-Aktivierung müssen
DNS, Routing und veröffentlichte Containeradressen mitgeprüft werden.

## Pangolin später installieren

Der gesperrte Dienstbenutzer `pangolin` besitzt ein eigenes Home unter `/srv` und
Sub-UID-/Sub-GID-Bereiche für Rootless-Container. systemd-Lingering ist vorbereitet.
Die User-systemd-Instanz ist vom erfolgreichen Start der Firewall und `/srv`
abhängig. Quadlet-Dateien kommen später nach:

```text
/srv/pangolin/.config/containers/systemd/
```

Verwaltung als root nach `su -`, ohne interaktiven Login des Dienstbenutzers:

```sh
uid=$(id -u pangolin)
runuser -u pangolin -- env XDG_RUNTIME_DIR="/run/user/$uid" \
  DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$uid/bus" \
  sh -c 'cd "$HOME" && exec systemctl --user status'
```

Für direkte Podman-Aufrufe denselben Kontext mit `cd "$HOME"` verwenden, etwa
`exec podman info`. Ein für `pangolin` unzugängliches Arbeitsverzeichnis wie
`/root` kann sonst den Rootless-Aufruf verhindern.

Die vorbereitete Firewall leitet TCP 80 nach 8080 und TCP 443 nach 8443 um.
Der spätere rootless Stack veröffentlicht daher die internen Webports auf
**Hostport 8080 bzw. 8443**; UDP 51820 und 21820 werden unverändert veröffentlicht.
So muss `net.ipv4.ip_unprivileged_port_start` nicht global abgesenkt werden.

Containerlogging verwendet journald. Images sollen später auf überprüfte Versionen
oder Digests festgelegt werden; kein automatisches Container-Update ist aktiviert.
Container erhalten beim Deployment passende Speicher-/Prozesslimits und nur die
nachweislich benötigten Capabilities; schreibgeschützte Root-Dateisysteme sind
vorzuziehen, soweit die jeweilige Komponente sie unterstützt.
Die spätere Installation muss Gerbil/WireGuard, Quell-IP-Erhaltung, Zertifikate,
Subdomain-/Pfadrouting und Neustartfestigkeit zusammen testen. Unterpfade setzen
zusätzlich voraus, dass die jeweilige Anwendung einen URL-Präfix unterstützt.

**Rootless ist vorbereitet, aber ein funktionierender Pangolin-Stack ist damit noch
nicht nachgewiesen.** Falls einzelne Komponenten rootful benötigt werden, muss die
Firewall einschließlich der Webport-Weiterleitung und gegebenenfalls Forwarding
gezielt angepasst werden. Kein `--privileged`, kein globales Freigeben von Forwarding
und kein Docker-Socket als pauschale Problemlösung.

## Updates und Mail

Debian-Paketupdates laufen automatisch. Dienste dürfen durch Paketverwaltung und
needrestart neu gestartet werden. Automatische **Systemneustarts sind deaktiviert**;
erforderliche Neustarts erfolgen manuell über das 1blu-Panel.

Mailversand: `smtp.zoho.eu:587`, STARTTLS mit Zertifikatsprüfung, Benutzer und
Absender `peter@butzies.de`. Das Passwort wird ausschließlich lokal in
`/etc/msmtp/zoho.conf` als native SMTP-Konfiguration abgelegt (root, 0600;
Verzeichnis 0700). `/etc/msmtprc` verweist darauf. Im Repository liegt nur eine
Vorlage ohne Passwort. Eine gezielte AppArmor-Regel erlaubt das Lesen dieser
Datei; externe Passwort-Helfer sind für die Benachrichtigung nicht erforderlich.
Bei aktivierter
Zoho-Zwei-Faktor-Anmeldung ist gegebenenfalls ein App-Passwort nötig.

Nach Paketänderungen und täglich gegen 09:00 Uhr prüft ein systemd-Dienst den
Neustartbedarf. Neue Meldungen werden sofort, unveränderte frühestens nach
24 Stunden erneut versandt. Fehlgeschlagene Zustellungen werden nicht als
erfolgreich markiert. Updates laufen auch bei SMTP-Problemen weiter.

Prüfbefehle nach dem ersten Start:

```sh
sshd -t
sshd -T
nft list ruleset
findmnt
vgs
systemctl status nftables ssh auditd
systemctl list-timers vps-restart-notify.timer apt-daily-upgrade.timer
journalctl -u vps-restart-notify.service
```

## Lokale Prüfung

Docker wird nur auf dem Entwicklungsrechner und in der CI für kurzlebige
Debian-Testcontainer verwendet. Auf dem VPS ist Podman vorgesehen.

```sh
docker build -f tests/Dockerfile -t myvps-check:local .
docker run --rm --network none --cap-add NET_ADMIN myvps-check:local
python3 tests/check-network.py
```

Die Tests gleichen die kopierbare URL mit README, Bootzeile und Prüfbericht ab
und erkennen einen versehentlich angehängten Zeilenumbruch. Sie simulieren
die Rechte im GitHub-Archiv und prüfen die Zielrechte, die vollständige
Logrotate-Konfiguration und die Syslog-Einstellung. Sie prüfen außerdem
Shell-, Preseed- und nftables-Syntax, effektive SSH-/APT-Werte sowie die
Benachrichtigungen ohne echte Mails. Der Netzwerktest startet kurz einen
weiteren lokalen Container ohne veröffentlichte Hostports
und prüft Portweiterleitungen, SSH-Anmeldung und die su-Beschränkung. Ein lokaler
VM-Test ist zusätzlich nötig, um Passwortdialoge, Partitionierung und den
vollständigen Installerablauf zu prüfen. Siehe [Prüfbericht](docs/REVIEW.md).

## Quellen

- [Debian-Startmenü und Bootparameter](https://www.debian.org/releases/trixie/amd64/ch05s01.de.html#boot-screen)
- [Debian-Installer im automatisierten Modus](https://www.debian.org/releases/trixie/amd64/apbs02.de.html#preseed-auto)
- [Remmina zur Übertragung der Zwischenablage als Tastendrücke](https://remmina.gitlab.io/remminadoc.gitlab.io/rcw_8c_source.html#l02094)
- [GNOME-Tastaturbelegung wechseln](https://help.gnome.org/gnome-help/keyboard-layouts.html.de)
- [Debian: Preseeding](https://www.debian.org/releases/trixie/amd64/apbs04.en.html)
- [Pangolin: Containerkonfiguration](https://docs.pangolin.net/self-host/manual/docker-compose)
- [Pangolin: Netzwerk und Ports](https://docs.pangolin.net/self-host/dns-and-networking)
- [Podman: Quadlet](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)
- [Debian: needrestart](https://manpages.debian.org/trixie/needrestart/needrestart.1.en.html)
