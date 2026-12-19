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
