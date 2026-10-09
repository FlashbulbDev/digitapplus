#!/bin/bash
# Digitap+ - hulpprogramma "openen" installeren op een Mac.
# Eenmalig, enkel voor deze gebruiker, geen beheerdersrechten nodig.
# Starten in Terminal:  bash "<pad naar dit bestand>"
# Wat het doet: het hulpprogramma (hieronder) naar ~/Library/DigitapPlus
# kopieren en aanmelden bij elke Chromium-browser (Chrome, Edge, Brave,
# Chromium, Vivaldi, Arc, Ecosia). Verwijderen: die map wissen, en
# NativeMessagingHosts/be.digitapplus.open.json in de map van de browser.
set -e
NAME='be.digitapplus.open'
# Extensie-ID: uit de bestandsnaam ("... (<id>).sh", zo zet Digitap+ het in
# Downloads), anders de ID's van de winkels
STORE_IDS=''
FROM_NAME=$(basename "$0" | sed -n 's/.*(\([a-p]\{32\}\)).*/\1/p')
ORIGINS=''
SEEN=' '
for id in $FROM_NAME $STORE_IDS; do
  case "$SEEN" in *" $id "*) continue ;; esac
  SEEN="$SEEN$id "
  if [ -n "$ORIGINS" ]; then ORIGINS="$ORIGINS, "; fi
  ORIGINS="$ORIGINS\"chrome-extension://$id/\""
done
if [ -z "$ORIGINS" ]; then
  echo "Geen extensie-ID gevonden. Download dit bestand via Digitap+:"
  echo "knop D+ in de balk > Hulpprogramma > Installeren."
  exit 1
fi
DEST="$HOME/Library/DigitapPlus"
HOST="$DEST/digitap-open.sh"
mkdir -p "$DEST"
cat > "$HOST" <<'DIGITAP_HOST'
#!/bin/bash
# ============================================================
# Digitap+ — hulpprogramma "openen" voor macOS (native messaging host)
#   Zelfde taak als digitap-open.ps1 op Windows. De extensie mag zelf geen
#   bestand openen met After Effects & co. Dit scriptje doet dat wel, maar
#   enkel:
#     - voor bestanden in ~/Downloads/Digitap+ cache/
#     - met een projectextensie (.aep, .prproj, .psd, …)
#   "open" start het standaardprogramma van dat type en haalt het naar
#   voren; apart venster-zoeken zoals op Windows is niet nodig.
#   Protocol: 4 bytes lengte (eigen bytevolgorde) + JSON op stdin/stdout.
#     {"ping":true}                       → {"ok":true,"version":1}
#     {"open":"…","open64":"<base64>"}    → {"ok":true} of {"ok":false,"error":…}
#                                           daarna {"stage":"focus","ok":true,"app":"open"}
#   Het pad komt ook als base64 mee (open64, background.js): zo hoeft dit
#   script geen JSON te ontleden, enkel een base64-reeks uit te knippen.
#   Enkel standaardgereedschap van macOS (bash 3.2, dd, od, sed, base64,
#   open): niets te installeren.
#   Geïnstalleerd via het menu "?" van Digitap+ (installatiebestand .sh).
# ============================================================

VERSION=1
ALLOWED=' aep aepx prproj psd psb ai indd idml blend c4d mogrt xd sketch fig aup3 fla drp hip ma mb max '
export LC_ALL=C

# Antwoord: lengte als 4 bytes (little-endian, zoals elke Mac) + JSON (ASCII)
send() {
  local n=${#1}
  printf "\\$(printf '%03o' $((n & 255)))\\$(printf '%03o' $(((n >> 8) & 255)))\\$(printf '%03o' $(((n >> 16) & 255)))\\$(printf '%03o' $(((n >> 24) & 255)))"
  printf '%s' "$1"
}

# Precies n bytes van stdin (dd per byte: head kan meer inlezen dan het geeft)
read_bytes() { dd bs=1 count="$1" 2>/dev/null; }

LEN=$(read_bytes 4 | od -An -tu4 | tr -d ' \n')
[ -z "$LEN" ] && exit 0
if [ "$LEN" -le 0 ] || [ "$LEN" -gt 65536 ]; then
  send '{"ok":false,"error":"ongeldig bericht"}'; exit 0
fi
MSG=$(read_bytes "$LEN")

case "$MSG" in
  *'"ping":true'*) send '{"ok":true,"version":'"$VERSION"'}'; exit 0 ;;
esac

B64=$(printf '%s' "$MSG" | sed -n 's|.*"open64":"\([A-Za-z0-9+/=]*\)".*|\1|p')
if [ -z "$B64" ]; then send '{"ok":false,"error":"geen bestand"}'; exit 0; fi
FILE=$(printf '%s' "$B64" | base64 --decode 2>/dev/null)

ROOT="$HOME/Downloads/Digitap+ cache/"
case "$FILE" in
  "$ROOT"*) ;;
  *) send '{"ok":false,"error":"enkel bestanden uit Downloads/Digitap+ cache"}'; exit 0 ;;
esac
case "$FILE" in
  */../*|*/./*) send '{"ok":false,"error":"ongeldig pad"}'; exit 0 ;;
esac

EXT=$(printf '%s' "${FILE##*.}" | tr '[:upper:]' '[:lower:]' | tr -cd 'a-z0-9')
case "$ALLOWED" in
  *" $EXT "*) ;;
  *) send '{"ok":false,"error":"type .'"$EXT"' wordt niet geopend"}'; exit 0 ;;
esac
if [ ! -f "$FILE" ]; then send '{"ok":false,"error":"bestand niet gevonden"}'; exit 0; fi

if open "$FILE" 2>/dev/null; then
  send '{"ok":true}'
  send '{"stage":"focus","ok":true,"app":"open"}'
else
  send '{"ok":false,"error":"openen mislukt"}'
fi
DIGITAP_HOST
chmod 755 "$HOST"
xattr -c "$HOST" 2>/dev/null || true
MANIFEST=$(printf '{\n  "name": "%s",\n  "description": "Digitap+: projectbestanden uit de cachemap openen",\n  "path": "%s",\n  "type": "stdio",\n  "allowed_origins": [%s]\n}\n' "$NAME" "$HOST" "$ORIGINS")
AS="$HOME/Library/Application Support"
n=0
for d in "$AS/Google/Chrome" "$AS/Google/Chrome Beta" "$AS/Chromium" "$AS/Microsoft Edge" \
         "$AS/BraveSoftware/Brave-Browser" "$AS/Vivaldi" "$AS/Arc/User Data" \
         "$AS"/*[Ee]cosia* "$AS"/*[Ee]cosia*/*; do
  [ -f "$d/Local State" ] || continue
  mkdir -p "$d/NativeMessagingHosts"
  printf '%s' "$MANIFEST" > "$d/NativeMessagingHosts/$NAME.json"
  echo "  aangemeld bij: ${d#$AS/}"
  n=$((n + 1))
done
echo ""
if [ "$n" -eq 0 ]; then
  echo "Geen browser gevonden in $AS. Start de browser eens en probeer opnieuw."
  exit 1
fi
echo "Digitap+ hulpprogramma is geinstalleerd (versie 1)."
echo "Map: $DEST"
echo "Terug naar Digitap: projectbestanden openen voortaan vanzelf."
echo "Dit installatiebestand mag je nu verwijderen."
