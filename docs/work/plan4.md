# MyBuddy: meldingen openen de juiste pagina, periode met verschuiving, Tijdlijn in de zijbalk (bouwplan 4)

Peildatum 14 december 2026. Basis: `HEAD` b0ac38d (plan 3 klaar, CI groen). Werkwijze: onderzoek → bouw (rekenmotor eerst, op Linux
getest) → test (Core-tests, app- en UI-tests in CI).

## Onderzoek

- Een melding opent nu alleen de app; de tekst zegt "Kijk bij Verdelen" of "Kijk bij Dag voor dag", maar je komt er niet vanzelf.
- plan.md (risico 4): "een periode kan een paar dagen vóór de uitbetaling eindigen … een verschuiving in dagen kan later".
- De Tijdlijn staat in de Bibliotheek, de rij pictogrammen, de gids en Zoeken, maar niet in de zijbalk van iPad en Mac.

## A. Een melding opent de pagina waar ze over gaat

- `Reminder.link` (Core, tekst: `distribute`, `cashflow`, `pot:<id>`, `goal:<id>`); `ReminderLink.destination(_:)` (Navigation) maakt er een
  `Destination` van. Salaris en overschrijvingen → Verdelen, saldo onder nul → Dag voor dag, doel → de spaarpot of het doel.
- `ReminderScheduler` zet de link in `userInfo`; `NotificationRouter` (delegate van `UNUserNotificationCenter`) geeft een tik door aan de
  router (`router.go`), en toont meldingen ook als de app open is.
- Tests: `ReminderLinkTests` (elke soort, onbekend en kapotte id's), `ReminderTests` (elke melding heeft een link).

## B. De periode van de uren kan eerder eindigen

- `WorkSettings.periodOffsetDays` (0…27, alleen opgeslagen als het niet 0 is): de periode schuift zoveel dagen terug.
  `WorkPeriods.period(forPayoutOn:salary:basis:offsetDays:)`; `workReport` en de pagina Werkuren gebruiken het.
- Werkuren › Periode: "Periode eindigt … dagen eerder" (stapper) met de datums van de volgende uitbetaling.
- Tests: `WorkPeriodOffsetTests` (maand, om de 2 weken, vorige periode, opslag, standaard 0 verandert niets).

## C. Tijdlijn in de zijbalk

- `AppTab.timelineItem` in `AppTab.sidebarItems` (iPad en Mac), met de naam en het symbool uit de catalogus (`SidebarItemTests`).
