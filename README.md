# Bremer Abfallkalender

Lädt den Abfallkalender der [Bremer Stadtreinigung](https://www.die-bremer-stadtreinigung.de/abfallkalender)
für eine Adresse als ICS-Datei herunter und bereinigt ihn, sodass er sich
gut in einen Kalender (z. B. Google, Thunderbird, Nextcloud) importieren lässt.

## Voraussetzungen

- `zsh`
- `curl`
- `python3` (nur Standardbibliothek)

## Verwendung

```zsh
./abfallkalender.zsh "<Straße>" <Hausnummer>
```

Beispiel:

```zsh
./abfallkalender.zsh "Meine Straße" 11
```

Das Ergebnis wird im aktuellen Verzeichnis nach `<Straße>_<Hausnummer>.ics`
geschrieben; Leerzeichen werden dabei durch `_` ersetzt
(im Beispiel: `Meine_Straße_11.ics`).

Liefert der Server keinen Kalender (z. B. bei einer unbekannten Adresse),
bricht das Skript mit einer Fehlermeldung ab.

## Bereinigung

`clean_ics.py` übernimmt die Aufbereitung der heruntergeladenen Datei:

- Termine, die vor dem heutigen Tag liegen, werden entfernt.
- `DESCRIPTION`-Einträge werden entfernt.
- Erinnerungen (`VALARM`-Blöcke) werden entfernt.
- Fallen „Restmüll“ und „Bioabfall“ auf denselben Tag, werden sie zu einem
  Termin „Abfuhr: Restmüll / Bioabfall“ zusammengefasst.

Das Python-Skript lässt sich auch einzeln auf eine vorhandene ICS-Datei anwenden:

```zsh
python3 clean_ics.py <eingabe.ics> [ausgabe.ics]
```

Ohne Ausgabedatei wird nach `abfuhrtermine_bereinigt.ics` geschrieben.

## In einen Nextcloud-Kalender hochladen (CalDAV)

`caldav_upload.zsh` lädt die Termine einer (bereinigten) ICS-Datei per CalDAV
in einen Nextcloud-Kalender. Von dort synchronisiert ihn das Smartphone
(Android z. B. mit DAVx⁵, iOS über ein CalDAV-Konto).

```zsh
./abfallkalender.zsh "Meine Straße" 11
./caldav_upload.zsh Meine_Straße_11.ics
```

- Existiert der Kalender noch nicht, wird er angelegt.
- Jeder Termin wird unter seiner UID gespeichert; ein erneuter Lauf
  aktualisiert vorhandene Termine, statt Duplikate zu erzeugen.

Konfiguration über Umgebungsvariablen:

| Variable                 | Bedeutung                                    |
|--------------------------|----------------------------------------------|
| `NEXTCLOUD_URL`          | Basis-URL, z. B. `https://cloud.example.de`  |
| `NEXTCLOUD_USER`         | Nextcloud-Login (Benutzername oder E-Mail)   |
| `NEXTCLOUD_APP_PASSWORD` | App-Passwort (Einstellungen → Sicherheit)    |
| `NEXTCLOUD_CALENDAR`     | Kalendername in der URL, Standard `abfuhrtermine` |

Am bequemsten setzt man sie mit [mise](https://mise.jdx.dev/) in einer
`mise.local.toml` (steht in `.gitignore`), das Passwort kommt aus `gopass`:

```toml
[env]
NEXTCLOUD_URL = "https://cloud.example.de"
NEXTCLOUD_USER = "benutzer"
NEXTCLOUD_CALENDAR = "abfuhrtermine"
NEXTCLOUD_APP_PASSWORD = "{{ exec(command='gopass show -o nextcloud/app-passwort') }}"
```

Danach einmalig `mise trust` ausführen.
