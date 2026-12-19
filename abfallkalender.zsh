#!/usr/bin/env zsh
# Lädt den Abfallkalender der Bremer Stadtreinigung für eine Adresse,
# bereinigt ihn mit clean_ics.py und schreibt ihn nach <Straße>_<Hausnummer>.ics.
#
# Aufruf: ./abfallkalender.zsh "Meine Straße" 11

emulate -L zsh
setopt err_exit no_unset pipe_fail

if (( $# != 2 )); then
  print -u2 "Aufruf: ${0:t} <Straße> <Hausnummer>"
  exit 1
fi

strasse=$1
hausnummer=$2
script_dir=${0:A:h}

# Ausgabedatei: Leerzeichen durch '_' ersetzen
outfile="${strasse// /_}_${hausnummer// /_}.ics"

# URL-Kodierung (UTF-8, z. B. ü -> %C3%BC, Leerzeichen -> %20)
urlencode() {
  python3 -c 'import sys, urllib.parse; print(urllib.parse.quote(sys.argv[1], safe=""))' "$1"
}

url="https://www.die-bremer-stadtreinigung.de/api/c-trace/app/garbage-file-ics?street=$(urlencode "$strasse")&houseNo=$(urlencode "$hausnummer")"

tmpdir=$(mktemp -d)
trap 'rm -rf -- "$tmpdir"' EXIT
raw="$tmpdir/raw.ics"

curl --fail --silent --show-error --location --compressed \
  -H 'User-Agent: Mozilla/5.0 (X11; Linux x86_64; rv:161.0) Gecko/20100101 Firefox/161.0' \
  -H 'Accept: text/calendar,text/html,*/*;q=0.8' \
  -H 'Accept-Language: de-DE,en;q=0.9' \
  -H 'Referer: https://www.die-bremer-stadtreinigung.de/abfallkalender' \
  -o "$raw" "$url"

if ! grep -q 'BEGIN:VCALENDAR' "$raw"; then
  print -u2 "Fehler: Antwort ist keine ICS-Datei (Adresse korrekt?)"
  exit 1
fi

python3 "$script_dir/clean_ics.py" "$raw" "$outfile"
