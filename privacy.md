# Digitap+ — privacy

*Laatst bijgewerkt: 9 oktober 2026*

Digitap+ is een browserextensie voor docenten. Ze maakt
de leeromgeving (learning.ap.be) sneller en eenvoudiger: beoordelen, punten
doorgeven aan iBaMaFlex, pasfoto's en het uurrooster.

**Digitap+ is geen product van de school.** Het is een eigen project van
Laurens Lefebure (docent), los van de school.

## Kort

- Alles wat Digitap+ bewaart, blijft **op je eigen computer**.
- Digitap+ praat enkel met de diensten van de school waar je al toegang toe hebt:
  `learning.ap.be`, `ibamaflex.ap.be` en `ap.webuntis.com`.
- Er is **geen server van Digitap+**. Er gaan geen gegevens naar de maker of
  naar anderen. Geen statistieken, geen reclame, geen tracking. Niets wordt
  verkocht.

## Wat Digitap+ gebruikt, en waar het blijft

| Gegevens | Waarvoor | Waar het staat |
|---|---|---|
| Pagina's van de leeromgeving (cursussen, activiteiten, deelnemers, cijferrapport) | Pagina's meteen tonen ("opwarmen") | In de browser, bij learning.ap.be (Cache Storage) |
| Een kopie van je dashboard | De leeromgeving meteen openen | In de browser (opslag van de extensie) |
| Pasfoto's en namen van studenten uit iBaMaFlex | Foto's tonen bij beoordelen en in de deelnemerslijst | In de browser (opslag van de extensie) |
| Punten die je naar iBaMaFlex doorgeeft | Punten invullen in iBaMaFlex | Tijdelijk in de browser, tot het invullen klaar is |
| Je WebUntis-gebruikersnaam en -wachtwoord | Eén keer inloggen bij WebUntis | Het wachtwoord gaat **enkel rechtstreeks naar ap.webuntis.com** en wordt **niet bewaard**. Digitap+ bewaart enkel de app-sleutel die WebUntis teruggeeft, zoals de Untis-app op je gsm dat doet. |
| Je instellingen (schakelaars) | Digitap+ werkt zoals jij het instelde | In de browser, gesynchroniseerd via je eigen Chrome-account als je dat aan hebt |
| Adressen en laadtijden van bezochte pagina's van de leeromgeving (laatste 500) | Meten hoe snel Digitap+ is | In de browser |
| Bestanden uit ingediende ZIP's | Projectbestanden openen | Downloads/Digitap+ cache, na 7 dagen vanzelf gewist |

Digitap+ ziet enkel wat jij in de leeromgeving, iBaMaFlex en WebUntis zelf ook mag
zien. Het gebruikt daarvoor jouw bestaande aanmelding.

## Het hulpprogramma (optioneel)

Wil je projectbestanden uit een ZIP meteen openen (bv. After Effects), dan
kan je een klein hulpprogramma installeren. De knop "Installeren" in
Digitap+ downloadt daarvoor een installatiebestand van GitHub. Daarbij gaan
geen gegevens van jou mee. Het hulpprogramma opent enkel bestanden uit
`Downloads/Digitap+ cache` en stuurt niets door.

## Wissen

- **Alles van de extensie:** Digitap+ verwijderen uit Chrome.
- **Opgewarmde pagina's:** in het Digitap+-menu (knop D+) → "Leeromgeving
  opwarmen" uitzetten of "Wissen". Of in Chrome: Instellingen → Privacy →
  Sitegegevens → learning.ap.be wissen.
- **WebUntis-sleutel:** in het Digitap+-menu → WebUntis → "Vergeten".
- **Hulpprogramma:** de map `%LOCALAPPDATA%\DigitapPlus` (Windows) of
  `~/Library/DigitapPlus` (Mac) verwijderen.

## Wijzigingen

Verandert er iets aan wat Digitap+ met gegevens doet, dan past deze tekst
zich aan vóór de nieuwe versie verschijnt.

## Contact

Laurens Lefebure, lefebure.laurens@ap.be

---

### English summary

Digitap+ is an unofficial extension for a school's Moodle (learning.ap.be),
made by an individual teacher, not by the school. All data it handles
(cached Moodle pages, student names and photos from iBaMaFlex, grades
being entered, settings, a WebUntis app key) stays in the user's own
browser. It only communicates with the school's own services (learning.ap.be,
ibamaflex.ap.be, ap.webuntis.com), using the user's existing login. There is
no Digitap+ server; no data is sent to the developer or any third party, and
nothing is sold, shared, or used for advertising or analytics. The WebUntis
password is sent once, directly to ap.webuntis.com, and is never stored.
Contact: lefebure.laurens@ap.be
