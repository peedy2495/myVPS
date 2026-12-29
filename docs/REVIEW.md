# Prüfung und zusätzliches Review

Abgeschlossen am 29.12.2026. Installationsstand:
`b5b27dae94276088ecabdcace985f39eeda1914c`.
Die freigegebene Bootzeile ist in [INSTALL-BOOT.txt](INSTALL-BOOT.txt) hinterlegt.

Die zusätzliche Code- und Konfigurationsprüfung ergab nach den unten beschriebenen
Korrekturen keine offenen blockierenden Befunde für die Vorbereitung des VPS.

## Nachweise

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
| GitHub Actions für den Installationsstand | [Erfolgreich](https://github.com/peedy2495/myVPS/actions/runs/52531228810) |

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
Installer-Code geprüft. Die serielle Testoberfläche verwendete Englisch;
die produktive Bootzeile wählt Deutsch.

Es gab keine Installation auf dem echten 1blu-VPS und keinen gesonderten UEFI-
Bootversuch. Pangolin/Gerbil/Traefik sind gemäß Auftrag noch nicht installiert;
deren Integration, Tunnel, HTTPS-Zertifikate und Pfadrouting sind später zu prüfen.
Für den echten Zoho-Versand fehlt noch das erst auf dem VPS einzugebende Passwort.

Passwörter, Passwort-Hashes, private Schlüssel und lokale Testartefakte sind nicht
versioniert. Die einzigen versionierten SSH-Schlüssel sind die bereitgestellten
Public Keys.
