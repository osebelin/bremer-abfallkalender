#!/usr/bin/env python3
"""ICS-Datei aufräumen.

Liest eine ICS-Datei, entfernt
  * alle VEVENTs, deren DTSTART vor dem heutigen Tag liegt,
  * alle DESCRIPTION-Eigenschaften,
  * alle VALARM-Blöcke (Erinnerungen).

Aufruf:
    python3 clean_ics.py <eingabe.ics> [ausgabe.ics]

Ohne Ausgabedatei wird das Ergebnis nach 'abfuhrtermine_bereinigt.ics' geschrieben.
"""

import sys
from datetime import date

DEFAULT_OUTPUT = "abfuhrtermine_bereinigt.ics"


def unfold(lines):
    """RFC5545-Zeilenfaltung auflösen: Fortsetzungszeilen beginnen mit ' ' oder '\t'."""
    result = []
    for line in lines:
        line = line.rstrip("\r\n")
        if line[:1] in (" ", "\t") and result:
            result[-1] += line[1:]
        else:
            result.append(line)
    return result


def event_date(event_lines):
    """DTSTART eines VEVENTs als date zurückgeben (oder None)."""
    for line in event_lines:
        if line.startswith("DTSTART"):
            value = line.split(":", 1)[1]
            return date(int(value[0:4]), int(value[4:6]), int(value[6:8]))
    return None


def event_summary(event_lines):
    """SUMMARY eines VEVENTs zurückgeben (oder '')."""
    for line in event_lines:
        if line.startswith("SUMMARY"):
            return line.split(":", 1)[1]
    return ""


# Termine, die – falls am selben Tag – zu einem Termin verschmolzen werden.
MERGE_SUMMARIES = ["Abfuhr: Restmüll", "Abfuhr: Bioabfall"]
MERGE_TARGET = "Abfuhr: Restmüll / Bioabfall"


def merge_events(events):
    """VEVENTs am selben Tag mit den Summaries aus MERGE_SUMMARIES zusammenfassen.

    Reihenfolge bleibt erhalten; der zusammengefasste Termin erscheint an der
    Stelle des ersten der beiden zu verschmelzenden Termine.
    """
    # Tage bestimmen, an denen ALLE MERGE_SUMMARIES vorkommen.
    per_day = {}
    for ev in events:
        per_day.setdefault(event_date(ev), set()).add(event_summary(ev))
    merge_days = {d for d, s in per_day.items() if set(MERGE_SUMMARIES) <= s}

    result = []
    done = set()  # Tage, für die der zusammengefasste Termin schon gesetzt wurde
    for ev in events:
        day = event_date(ev)
        summary = event_summary(ev)
        if day in merge_days and summary in MERGE_SUMMARIES:
            if day in done:
                continue  # zweiten Einzeltermin verwerfen
            done.add(day)
            result.append(
                [f"SUMMARY:{MERGE_TARGET}" if l.startswith("SUMMARY") else l
                 for l in ev]
            )
        else:
            result.append(ev)
    return result


def strip_event(event_lines):
    """DESCRIPTION-Eigenschaften und VALARM-Blöcke aus einem VEVENT entfernen."""
    result = []
    in_alarm = False
    for line in event_lines:
        if line == "BEGIN:VALARM":
            in_alarm = True
            continue
        if in_alarm:
            if line == "END:VALARM":
                in_alarm = False
            continue
        if line.startswith("DESCRIPTION"):
            continue
        result.append(line)
    return result


def clean(lines, today):
    lines = unfold(lines)
    output = []
    events = []          # gesammelte, bereinigte VEVENT-Blöcke
    events_at = None     # Position, an der die Events eingefügt werden
    i = 0
    while i < len(lines):
        line = lines[i]
        if line == "BEGIN:VEVENT":
            j = i
            while j < len(lines) and lines[j] != "END:VEVENT":
                j += 1
            event = lines[i:j + 1]  # inkl. END:VEVENT
            start = event_date(event)
            if start is None or start >= today:
                if events_at is None:
                    events_at = len(output)
                events.append(strip_event(event))
            i = j + 1
        else:
            output.append(line)
            i += 1

    events = merge_events(events)
    if events_at is None:
        events_at = len(output)
    for event in reversed(events):
        output[events_at:events_at] = event
    return output


def main():
    if len(sys.argv) < 2:
        sys.exit("Aufruf: python3 clean_ics.py <eingabe.ics> [ausgabe.ics]")

    with open(sys.argv[1], encoding="utf-8") as f:
        lines = f.readlines()

    result = clean(lines, date.today())
    text = "\r\n".join(result) + "\r\n"

    output = sys.argv[2] if len(sys.argv) >= 3 else DEFAULT_OUTPUT
    with open(output, "w", encoding="utf-8") as f:
        f.write(text)
    print(f"Geschrieben: {output}", file=sys.stderr)


if __name__ == "__main__":
    main()
