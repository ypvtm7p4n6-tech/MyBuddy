# Plan 6: afwerking van functies, opties en paden

Peildatum 22 december 2026. Basis: `HEAD` a79cdf4. Werkwijze: elke pagina en optie in de code nalopen → de schermafbeeldingen bekijken →
herstellen → testen.

## Gevonden en hersteld

| Waar | Wat er misging | Nu |
|---|---|---|
| Home, Komende dagen | Een dag in de volgende maand opende de huidige maand | Dag voor dag opent op die dag (`Router.showDay`) |
| Tijdlijn | Een item opende altijd de huidige maand; de markering "Vandaag" werd per rij opnieuw berekend | De maand van het item; "Toon in Dag voor dag" gaat naar de dag; één berekening |
| Spaarpot, Dag voor dag | Opende op de laatst bekeken maand | De huidige maand |
| Gegevens, Startdatum, Werkuren | De melding na een knop onderaan stond buiten beeld; voorbeelddata en alles wissen gaven geen melding | De lijst scrolt naar de melding (`ListScaffold.noticeCount`) |
| Belegging zoeken | Tekst wissen tijdens het zoeken liet "Zoeken…" staan | Stopt meteen |
| Storten, opnemen, overboeken | Bewaar ging zonder uitleg uit bij te veel geld | Een regel zegt hoeveel er in de pot zit |
| Toekomstschatting, Noodbuffer | Een knop vulde een veld waar je in typte niet zichtbaar in | Het veld toont de nieuwe waarde |
| Noodbuffer | De melding over de spaarpot bleef staan na een andere keuze | Verdwijnt; er is een link naar de pot |
| Spaardoel, Toekomstschatting | "Pas aan in Instellingen" zonder link | Een knop naar Rekenen |
| Home, belegging met koers | Het menu bood "Waarde bijwerken", de pagina zelf niet | Overal gelijk |
| Instellingen, Meldingen | De korte tekst kon achterlopen | Volgt de instelling |
| Versnellers | "Werk 2 uur extra per week" had geen pictogram (het symbool bestaat niet) | `briefcase`, en een test op elk symbool |
| Lijsten | Titels van maandpagina's groen, de rest zwart | Allemaal zwart, met een even licht pijltje |
| Knoppen | Ongeveer 70 punten hoog | Ongeveer 50 punten |
| Grafieken | Overlappende maandlabels bij twee jaar; het laatste label viel weg | Een halfjaarstap; het laatste label staat links van zijn streepje |
| Home op de iPad | Van breed naar smal: de stippen stonden goed, de kaart niet | De carrousel scrolt naar de gekozen kaart |
| Voorbeelddata | Een waarde-update in de toekomst | Nooit later dan nu |

## Tests

`RouterMonthTests` (maand en dag), `SymbolTests` (elk symbool bestaat), `AllPagesUITests` (elke pagina opent en scrolt, met voorbeelddata en
in een lege app; de melding na Alles wissen; een item op de Tijdlijn opent zijn eigen dag).
