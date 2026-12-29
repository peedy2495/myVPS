# Prüfung und zusätzliches Review

Stand vom 29.12.2026. Für Neuinstallationen gilt der Commit
`728636adb0d614af1a932c65f50c06a7ab5c7c0a`.
Für **Advanced options → Automated install** ist die
[reine URL](INSTALL-URL.txt) vorgesehen. Die [alternativen Bootparameter](INSTALL-BOOT.txt)
verweisen auf denselben Commit.

## Nachprüfung auf dem 1blu-VPS

Die Installation mit `b5b27dae94276088ecabdcace985f39eeda1914c` wurde
abgeschlossen. Nach dem Start vom Datenträger wurden drei Abweichungen
festgestellt. Die gezielten Korrekturen wurden zunächst in einer isolierten
VM und danach auf dem laufenden VPS geprüft. Die ursprüngliche Installation
und ihr Revisionsnachweis blieben erhalten.

1. **Dateirechte und Logrotation.** Das GitHub-Archiv liefert gruppenschreibbare
   Verzeichnisse und Dateien. Beim Kopieren mit `cp -a` gingen diese Rechte
   auf Systemverzeichnisse über. Logrotate verwarf die Regel `vps-local`.
   Der Installer setzt jetzt pro Datei einen festen Modus und erhält vorhandene
   Verzeichnisrechte. Auf dem VPS wurden die betroffenen Rechte berichtigt.
   Die Prüfung von `/etc/logrotate.conf` mit `--debug` bezog die Regel ein
   und endete mit Status 0.
2. **Journal.** Debians `syslog.conf` setzte die Weiterleitung nach der
   Projektkonfiguration erneut auf `yes`. Eine [lokale Maskierung](https://manpages.debian.org/trixie/systemd/journald.conf.5.en.html)
   deaktiviert diese Vorgabe. Nach dem Neustart von `systemd-journald` war
   nur `ForwardToSyslog=no` gesetzt. Die Größen- und Zeitgrenzen blieben aktiv.
3. **IPv6-Redirects.** Zusätzlich zu `all` und `default` wird die Einstellung
   [pro Schnittstelle angewendet](https://manpages.debian.org/trixie/systemd/sysctl.d.5.en.html).
   Auf dem VPS meldeten alle Schnittstellen einschließlich `ens3` den Wert 0.

Eine neue SSH-Verbindung mit Schlüssel gelang. Die Boot-ID blieb unverändert,
systemd meldete keine fehlgeschlagenen Units. Die aktiven Firewall-Regeln
enthielten die beiden Drop-Policies und vier Web-Weiterleitungen. Die neun
Audit-Regeln waren geladen. Die freie LVM-Reserve auf dem VPS mit 64 GiB
betrug 11,49 GiB. Der Hostname ist nur lokal vorgesehen.

Für den neuen Installationsstand wurde das von GitHub geladene Quellarchiv
mit dem Git-Stand abgeglichen. In einem separaten Debian-13-Container wurde
die Zielkonfiguration direkt aus diesem Archiv ausgeführt. Verzeichnisrechte,
Logrotation, Journalvorgaben und SSH-Konfiguration bestanden die Prüfung.

## Start über das BIOS-Menü

In einer separaten lokalen VM wurde Debian 13.8 Netinst direkt von der ISO
über **Advanced options → Automated install** gestartet. Die Bootzeile blieb
unverändert. Der Menüeintrag setzt `auto=true priority=critical`. Im Feld
**Location of initial preconfiguration file** wurde nur die HTTPS-Adresse aus
[INSTALL-URL.txt](INSTALL-URL.txt) eingegeben.

Debian übernahm die vollständige URL in `preseed/url` und wechselte auf die
deutsche Oberfläche und Tastaturbelegung. Nach Eingabe und Bestätigung des
Root-Testpassworts erschien die Passwortfrage für den neuen Benutzer.
In der Installer-Konsole wurde `passwd/username=sysadmin` geprüft.

Dieser Test endete vor der Partitionierung. Die VM bezog ihre Netzwerkkonfiguration
per DHCP. Der manuelle IPv4-Dialog vor der URL-Eingabe wurde an der 1blu-Konsole
beobachtet. Die Übertragung über Remmina und die Korrektur von `?` zu `/` wurden
in der VM nicht getestet.

## Weitere Nachweise aus Container und VM

| Prüfung | Ergebnis |
|---|---|
| ShellCheck, Preseed-/TOML-/systemd-/nftables-Konfiguration | Bestanden |
| Sechs Python-Tests: Neustartbedarf, Mailwiederholung, fehlgeschlagene Zustellung, sichere SMTP-Konfiguration | Bestanden |
| Native msmtp-Konfigurationsprüfung, Dateirechte und AppArmor-Policy-Kompilierung | Bestanden |
| Externe Testzugriffe auf TCP 80/443 | Erreichen interne Testlistener auf 8080/8443 |
| Direkte externe Testzugriffe auf TCP 22/8080/8443 | Gesperrt |
| SSH mit Public Key als sysadmin auf TCP 22822 | Erfolgreich |
| Root-SSH und SSH-Passwortanmeldung | Abgewiesen |
| su zu root | sysadmin erlaubt; anderer Benutzer trotz richtigem Root-Passwort abgewiesen |
| Native Debian-Installer-Auswahl des Abschaltbefehls | Exit-Code 22 = poweroff; kein reboot |
| GitHub Actions für den korrigierten Stand `728636a` | [Erfolgreich](https://github.com/peedy2495/myVPS/actions/runs/52602484045) |
| GitHub Actions für den ursprünglichen Stand `b5b27da` | [Erfolgreich](https://github.com/peedy2495/myVPS/actions/runs/52531228810) |

Zusätzlich lief Debian 13.8 Netinst auf einer lokalen KVM-VM mit 2 CPU-Kernen,
4 GiB RAM und einer 64.000.000.000 Byte großen VirtIO-Platte. Das originale
Netinst-ISO wurde per SHA-512 gegen die Debian-Prüfsummen geprüft.

In der VM bestätigt:

- Root- und sysadmin-Passwörter werden interaktiv abgefragt und bestätigt.
- Die Konfiguration wird über HTTPS von einem festen GitHub-Commit geladen.
- BIOS-/GRUB-Installation und anschließender Start von Festplatte funktionieren.
- Hostname `vps.butzies.de`, SSH, nftables und auditd sind nach dem Start aktiv.
- Eigenständige Dateisysteme für `/var`, `/var/log`, `/var/log/audit`, `/var/tmp`
  und `/srv`; `/tmp` als begrenztes tmpfs.
- `vg_vps` hat 58,10 GiB Gesamtgröße und 7,10 GiB freie Extents; `/srv` hat
  28,00 GiB. Das temporäre Reserve-Volume und sein fstab-Eintrag sind entfernt.
- Der Dienstbenutzer besitzt einen aktiven systemd-User-Manager mit Lingering.
- Podman meldet Rootless-Betrieb mit GraphRoot `/srv/pangolin/storage`.
  Ein Testcontainer lief mit schreibgeschütztem Root-Dateisystem, ohne Netzwerk
  und ohne Capabilities; sein Image wurde anschließend wieder entfernt.
- Automatische Systemneustarts sind in der wirksamen APT-Konfiguration deaktiviert.
- Eine lokale SMTP-Testkonfiguration wurde unter dem erzwungenen msmtp-AppArmor-
  Profil sowie `NoNewPrivileges`, `ProtectSystem`, `ProtectHome` und `PrivateTmp`
  erfolgreich gelesen. `msmtp --pretend` versendet dabei keine Nachricht.

## Gefundene und behobene Punkte

1. **LVM-Restplatz:** partman vergrößert das letzte Volume auch bei festen
   Maximalgrößen. Ein temporäres Reserve-Volume nimmt den Rest auf und wird am
   Ende gezielt freigegeben. Mountquelle und Volume werden vor dem Entfernen
   auf Übereinstimmung geprüft.
2. **LVM im Installer-Chroot:** Die Zielsystem-LVM-Version kann auf eine udev-
   Bestätigung warten, obwohl das Volume bereits entfernt ist. `--noudevsync`
   verhindert diese Wartephase. Die korrigierte Abschlusskonfiguration wurde
   mit einem neu erzeugten Reserve-Testvolume im laufenden Installer-Chroot
   erneut ausgeführt und lief vollständig durch.
3. **Zusätzliche Paketabfrage:** Die AppArmor-Frage von msmtp ist ausdrücklich
   mit `true` vorbelegt. Die Passwortfragen bleiben weiterhin unvorbelegt.
4. **Abschaltmodus:** `exit/halt=true` übersteuert `exit/poweroff=true`.
   Deshalb ist halt ausdrücklich false und poweroff true. Die Auswahl wurde
   mit dem originalen `exit-command` aus dem Netinst-Initrd nachgeprüft.
5. **SMTP und Härtung:** Ein externer `passwordeval`-Helfer scheiterte am
   Zusammenspiel von AppArmor und NoNewPrivileges. Stattdessen wird eine native,
   ausschließlich lokal erzeugte SMTP-Konfiguration mit Modus 0600 verwendet.
   Eine enge AppArmor-Ergänzung erlaubt genau deren Lesen. Die Schutzoptionen
   bleiben aktiv; der korrigierte Weg wurde in der gestarteten VM geprüft.

## Grenzen des Nachweises

Der VM-Lauf diente auch der Fehleranalyse. Korrekturen wurden gezielt im
Installer-Chroot und im gestarteten System nachgetestet; nach den letzten kleinen
Preseed-Ergänzungen wurde kein weiterer vollständiger Installationslauf von einer
leeren Platte wiederholt. Die Abschaltentscheidung wurde separat am nativen
Installer-Code geprüft. Der serielle Testlauf verwendete Englisch. Der separate
Menütest bestätigte die Umstellung auf Deutsch nach dem Abruf der Preseed-Datei.

Der korrigierte Installer wurde nicht erneut auf eine leere VPS-Platte
angewendet. Ein Neustart des VPS nach der Korrektur und ein UEFI-Bootversuch
fanden nicht statt. Pangolin, Gerbil und Traefik werden erst später
installiert. Dann sind Integration, Tunnel, HTTPS-Zertifikate und Pfadrouting zu prüfen.
Die Zustellung über Zoho wurde bei der Nachprüfung nicht getestet.

Passwörter, Passwort-Hashes, private Schlüssel und lokale Testartefakte sind nicht
versioniert. Die einzigen versionierten SSH-Schlüssel sind die bereitgestellten
Public Keys.
