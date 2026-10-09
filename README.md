# Digitap+

Onofficiële browserextensie voor Digitap (de Moodle van AP Hogeschool) voor
docenten: sneller beoordelen, punten naar iBaMaFlex, pasfoto's en sneltoetsen.
Digitap+ is geen product van AP Hogeschool.

Deze repository bevat enkel:

| Bestand | Wat |
|---|---|
| [`privacy.md`](privacy.md) | Wat Digitap+ met gegevens doet (privacytekst) |
| `digitapplus-installeren-windows.cmd` | Installatiebestand van het optionele hulpprogramma (Windows) |
| `digitapplus-installeren-mac.sh` | Installatiebestand van het optionele hulpprogramma (macOS) |

## Het hulpprogramma

Optioneel. Het opent een projectbestand uit een ingediende ZIP (bv. After
Effects, Premiere, Photoshop) meteen in zijn programma. Het opent enkel
bestanden uit `Downloads/Digitap+ cache` en stuurt niets door.

Installeren gaat via Digitap+ zelf: knop **D+** in de balk → **Hulpprogramma**
→ **Installeren**. Dan zit het juiste extensie-ID al in de bestandsnaam.

- **Windows**: het `.cmd`-bestand één keer aanklikken. Geen
  beheerdersrechten nodig. Verwijderen: de map `%LOCALAPPDATA%\DigitapPlus`.
- **Mac**: in Terminal `bash "<pad naar het bestand>"` (Digitap+ toont de
  opdracht met een kopieerknop). Verwijderen: de map `~/Library/DigitapPlus`.

De installatiebestanden zijn gewone tekst: je kan ze vooraf lezen.

Contact: lefebure.laurens@ap.be
