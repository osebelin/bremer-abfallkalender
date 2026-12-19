#!/usr/bin/env zsh
# Lädt alle Termine einer ICS-Datei per CalDAV in einen Nextcloud-Kalender.
#
# Aufruf: ./caldav_upload.zsh Meine_Straße_11.ics
#
# Konfiguration über Umgebungsvariablen (z. B. per mise aus mise.local.toml):
#   NEXTCLOUD_URL           Basis-URL der Nextcloud, z. B. https://cloud.example.de
#   NEXTCLOUD_USER          Nextcloud-Login (Benutzername oder E-Mail-Adresse)
#   NEXTCLOUD_APP_PASSWORD  App-Passwort (Einstellungen → Sicherheit)
#   NEXTCLOUD_CALENDAR      Kalendername in der URL (Standard: abfuhrtermine)
#
# Fehlt der Kalender, wird er angelegt. Jeder Termin wird unter seiner UID
# gespeichert; ein erneuter Lauf aktualisiert vorhandene Termine also nur.

emulate -L zsh
setopt err_exit no_unset pipe_fail

if (( $# != 1 )); then
  print -u2 "Aufruf: ${0:t} <datei.ics>"
  exit 1
fi
icsfile=$1
[[ -r $icsfile ]] || { print -u2 "Fehler: Datei '$icsfile' nicht lesbar"; exit 1 }

: ${NEXTCLOUD_CALENDAR:=abfuhrtermine}
for var in NEXTCLOUD_URL NEXTCLOUD_USER NEXTCLOUD_APP_PASSWORD; do
  if [[ -z ${(P)var:-} ]]; then
    print -u2 "Fehler: Umgebungsvariable $var ist nicht gesetzt (mise.local.toml?)"
    exit 1
  fi
done

dav_root="${NEXTCLOUD_URL%/}/remote.php/dav"

# Zugangsdaten nicht auf der Kommandozeile übergeben (sonst in `ps` sichtbar),
# sondern über eine curl-Konfigurationsdatei.
tmpdir=$(mktemp -d)
trap 'rm -rf -- "$tmpdir"' EXIT
curlcfg="$tmpdir/curl.cfg"
( umask 077
  print -r -- "user = \"${NEXTCLOUD_USER}:${NEXTCLOUD_APP_PASSWORD}\"" > "$curlcfg" )

dav() {
  curl --silent --show-error --config "$curlcfg" "$@"
}

# Benutzer-ID ermitteln: Der Login (z. B. eine E-Mail-Adresse) muss nicht
# mit der ID übereinstimmen, die Nextcloud in den CalDAV-URLs verwendet.
principal=$(dav -X PROPFIND -H 'Depth: 0' -H 'Content-Type: application/xml; charset=utf-8' \
  --data '<d:propfind xmlns:d="DAV:"><d:prop><d:current-user-principal/></d:prop></d:propfind>' \
  "$dav_root/" | grep -oE '/principals/users/[^/<]+' | head -n1) || true
if [[ -z $principal ]]; then
  print -u2 "Fehler: Benutzer-ID nicht ermittelbar (URL, Benutzer und App-Passwort prüfen)"
  exit 1
fi
calendar_url="$dav_root/calendars/${principal:t}/${NEXTCLOUD_CALENDAR}/"

# Kalender anlegen, falls er noch nicht existiert
http_code=$(dav -o /dev/null -w '%{http_code}' -X PROPFIND -H 'Depth: 0' "$calendar_url")
case $http_code in
  207) ;;
  404)
    print -u2 "Kalender '${NEXTCLOUD_CALENDAR}' existiert nicht, lege ihn an …"
    dav --fail -o /dev/null -X MKCALENDAR -H 'Content-Type: application/xml; charset=utf-8' \
      --data-binary @- "$calendar_url" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<c:mkcalendar xmlns:d="DAV:" xmlns:c="urn:ietf:params:xml:ns:caldav">
  <d:set><d:prop>
    <d:displayname>${NEXTCLOUD_CALENDAR}</d:displayname>
    <c:supported-calendar-component-set><c:comp name="VEVENT"/></c:supported-calendar-component-set>
  </d:prop></d:set>
</c:mkcalendar>
EOF
    ;;
  401) print -u2 "Fehler: Anmeldung fehlgeschlagen (Benutzer/App-Passwort prüfen)"; exit 1 ;;
  *)   print -u2 "Fehler: Unerwartete Antwort $http_code von $calendar_url"; exit 1 ;;
esac

# ICS-Datei in einzelne Kalenderobjekte (<UID>.ics) aufteilen
python3 -I - "$icsfile" "$tmpdir/events" <<'PY'
import os, re, sys

src, outdir = sys.argv[1], sys.argv[2]
os.makedirs(outdir)
with open(src, encoding="utf-8") as f:
    text = f.read()
# Zeilenfaltung auflösen
lines = re.sub(r"\r?\n[ \t]", "", text).splitlines()

header, timezones, events, block = [], [], [], None
for line in lines:
    if line in ("BEGIN:VEVENT", "BEGIN:VTIMEZONE"):
        block = [line]
    elif block is not None:
        block.append(line)
        if line == "END:VEVENT":
            events.append(block); block = None
        elif line == "END:VTIMEZONE":
            timezones.append(block); block = None
    elif line.startswith(("VERSION:", "PRODID:")):
        header.append(line)

for ev in events:
    uid = next(l.split(":", 1)[1] for l in ev if l.startswith("UID"))
    name = re.sub(r"[^A-Za-z0-9._-]", "_", uid) + ".ics"
    out = ["BEGIN:VCALENDAR", *header]
    for tz in timezones:
        out += tz
    out += ev + ["END:VCALENDAR"]
    with open(os.path.join(outdir, name), "w", encoding="utf-8", newline="") as f:
        f.write("\r\n".join(out) + "\r\n")
PY

events=("$tmpdir"/events/*.ics(N))
if (( ${#events} == 0 )); then
  print -u2 "Keine Termine in '$icsfile' gefunden."
  exit 0
fi

for ev in $events; do
  dav --fail -o /dev/null -X PUT -H 'Content-Type: text/calendar; charset=utf-8' \
    --data-binary @"$ev" "${calendar_url}${ev:t}"
done
print -u2 "${#events} Termine nach '${NEXTCLOUD_CALENDAR}' hochgeladen."
