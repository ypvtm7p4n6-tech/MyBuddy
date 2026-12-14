# MyBuddy: lay-out, aanraken en menu's (bouwplan 5)

Peildatum 14 december 2026. Basis: `HEAD` 1adff9f. Werkwijze: onderzoek (screenshots van iPhone en iPad uit CI en de code) → plan → bouw →
test (UI-tests, screenshots).

## Onderzoek: wat de screenshots en de code laten zien

| # | Waar | Wat | Voorbeeld van Apple |
|---|---|---|---|
| 1 | Spaarpot en belegging (albumpagina) | Storten, Opnemen en Bewerken passen niet naast elkaar en staan onder elkaar; Bewerken zakt onder de balk. Bewerken staat al in het menu "…". | Apple Muziek: twee knoppen naast elkaar (Afspelen, Shuffle), de rest in "…" |
| 2 | Home, kaart "Nog te verdelen" | De drie kaarten zijn even hoog (die met de grafiek bepaalt het); deze kaart heeft een groot leeg midden. | App Store-kaarten: de ruimte draagt informatie |
| 3 | Bibliotheek, rij pictogrammen | "Maandoverzicht" breekt midden in het woord af ("Maan-doverzicht"). | Apple.com chapter nav: één regel per naam |
| 4 | Lijsten (Bibliotheek, Tijdlijn, rij pictogrammen) | Lang indrukken doet niets; alleen de planken van Home hebben een contextmenu. | Apple Muziek en TV: lang indrukken geeft acties en een voorbeeld |
| 5 | Grafiek Saldo per dag | Het label "Laagste" staat onder het laagste punt, op de datum-as. | Grafiek-labels binnen het vlak |

De code heeft geen `onTapGesture` (alles is een echte knop) en geen vaste maten onder de 44 punt voor iets wat je aanraakt.

## Bouw

1. `PotAlbumHeader` en `HoldingAlbumHeader`: twee pillen (Storten/Opnemen, Waarde bijwerken/…), Bewerken alleen in "…".
2. `HomeDistributeHero`: Inkomen, Uitgaven en Verdeeld als drie kleine cijfers onder het bedrag (dezelfde getallen als Verdelen,
   `MonthBoard`).
3. `LibraryChapterNav`: bredere vakjes, de naam op één regel die mag krimpen (geen afbreking midden in een woord).
4. Contextmenu met voorbeeld (`PageContextMenu`): op de rijen van de Bibliotheek, de rij pictogrammen en de Tijdlijn: "Openen" en voor een
   maandpagina "Open op deze maand"; op de Tijdlijn ook "Toon in Dag voor dag".
5. Grafiek: het label van een punt boven het punt en binnen het vlak (`overflowResolution`).

## Test

UI-test: lang indrukken op een rij van de Bibliotheek toont "Openen" en dat opent de pagina; screenshots van Home, Bibliotheek en een
spaarpot na de wijziging.
