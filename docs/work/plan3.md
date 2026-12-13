# MyBuddy: tijdlijn, avond- en nachttoeslag en meldingen (bouwplan 3)

Peildatum 13 december 2026. Basis: `HEAD` d94dcb8 (fase 3 van plan2 klaar; CI groen op iPhone, iPad en Mac). Werkwijze per spoor:
**onderzoek → bouw (eerst de rekenmotor in `App/Core`, Foundation-only en op Linux getest, dan het scherm) → test (Core-tests lokaal,
UI-test en screenshots in CI)**. Elk spoor wordt apart gecommit en gepusht; CI moet groen zijn voor het volgende begint.

## Onderzoek (gedaan)

- **Wat al bestaat**: gebeurtenissen per dag (`dayEventsByMonth`), het laagste banksaldo per maand (`lowestBankPoint(in:)`), de maand
  waarin een spaarpot zijn doel haalt (`potGoalMonth`), de maand waarin een levensdoel gehaald wordt (`analyze(_:).reachMonth`),
  loonwijzigingen (`salaryChanges`), de startdatum. Er is geen overzicht dat dit op één tijdas zet.
- **Uitgestelde uitbreidingen die de eerdere plannen noemen**: avond- en nachttoeslag ("een tijdvenster later een kleine uitbreiding",
  plan.md 7, risico 3) en meldingen ("Geen meldingen", system_architecture.md).
- **Voorbeelden van Apple**: Apple TV "Volgende" en Apple Muziek "Recent gespeeld" (één doorlopende rij in de tijd, nu als anker),
  Agenda en Wallet (gebeurtenissen per maand gegroepeerd, verleden grijzer dan toekomst), meldingen via `UNUserNotificationCenter`
  (lokaal, geen server).

## Spoor A: Tijdlijn (rekenmotor, functie, lay-out)

- **Rekenmotor** `App/Core/Timeline.swift`: `FinanceData.timeline(from:through:today:) -> [TimelineItem]`, gesorteerd op dag. Soorten:
  salaris (per dag samengevoegd), grote uitgave (≥ drempel), rente, loonwijziging, spaarpot haalt zijn doel, levensdoel gehaald,
  banksaldo onder nul (de eerste dag per maand), startdatum. Elk item heeft een dag, titel, uitleg, bedrag (centen, optioneel),
  `isPast` en een link (`Destination`). Doelen per maand krijgen de eerste dag van de maand en `isMonthOnly`.
- **Pagina** `Tijdlijn` (`Destination.timeline`, in de catalogus onder Plannen, dus ook in de Bibliotheek, de rij pictogrammen, de gids,
  Zoeken en de zijbalk): per maand een kop, "Vandaag" als anker waar de lijst opent, verleden gedempt; elke rij opent de pagina erachter.
- **Home**: de plank "Komende dagen" krijgt "Toon alles" naar de tijdlijn.
- **Tests**: `TimelineTests` (soorten, volgorde, drempel, verleden/toekomst, doelen, laag saldo, startdatum), UI-test (Bibliotheek →
  Tijdlijn → rij opent pagina).

## Spoor B: Avond- en nachttoeslag (rekenmotor)

- `PayRuleKind.timeWindow(start:end:)` in minuten van de dag (over middernacht mag: 22:00–06:00). Opslag `"window:1320-360"`; oudere
  apps slaan de regel over (`LossyArray`).
- `WorkLedger` splitst elk dagstuk van een dienst op de grenzen van de vensters; de factor van een minuut = de dagregels plus de
  vensters die die minuut raken, gecombineerd zoals nu (hoogste of optellen). De pauze wordt evenredig over de stukken verdeeld.
- Werkuren: "Toeslag toevoegen" krijgt "Avond of nacht" met twee tijdkiezers; de uitleg noemt het venster ("22:00 tot 06:00 × 1,5").
- **Tests**: venster binnen een dag, over middernacht, samen met zondag (hoogste en optellen), pauze over stukken, opslag rondreis,
  oudere app slaat over, en de bestaande eigenschapstests blijven groen.

## Spoor C: Meldingen (functie)

- **Rekenmotor** `App/Core/Reminders.swift`: `FinanceData.reminders(from:days:settings:)` → lijst met dag, tijd, titel en tekst:
  salaris komt binnen, geplande overschrijving naar spaarpotten, saldo dreigt onder nul, doel gehaald. Instellingen per soort
  (`ReminderSettings`, opslag per apparaat: meldingen zijn van het toestel).
- **App** `App/Notifications/ReminderScheduler.swift`: vraagt toestemming pas als je meldingen aanzet, plant de komende 30 dagen in via
  `UNUserNotificationCenter` en vervangt ze bij elke wijziging (id's zijn stabiel, dus niets dubbel).
- **Instellingen** pagina "Meldingen" (iPhone, iPad en Mac-pane) met een schakelaar per soort en de tijd van de dag.
- **Tests**: `ReminderTests` (soorten, tijden, geen dubbele id's, niets in het verleden, uit = leeg), scheduler-test met een nagemaakt
  meldingencentrum in `Tests/AppTests`.

## Volgorde en klaar

A → B → C. Klaar per spoor: Core-tests groen (lokaal en CI), iOS- en macOS-build groen, UI-test groen, screenshot bekeken, README en
system_architecture bijgewerkt.
