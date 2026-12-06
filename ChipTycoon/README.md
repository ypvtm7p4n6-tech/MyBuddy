# Chip Tycoon

Bouw een processorbedrijf van **1971 tot 2040**. Een tycoon-game voor **iPhone, iPad en Mac** in SwiftUI, geïnspireerd op games als PC Tycoon.

## Wat zit erin

- **Tijdlijn 1971–2040**: 25 procesnodes (10 µm → 0,7 nm), 15 architecturen, meer dan 70 onderzoeken en historische gebeurtenissen (oliecrisis, dotcom, chiptekort, AI-boom).
- **11 markten** die op hun eigen jaar opengaan: rekenmachines, thuiscomputers, pc's, spelcomputers, servers, laptops, automotive, telefoons, IoT, datacenters en AI-versnellers. Elke markt weegt snelheid, zuinigheid, prijs en betrouwbaarheid anders.
- **Chipontwerp**: kies node, architectuur, kernen, klok, cache en integratie en zie direct oppervlak, vermogen, yield, kostprijs en verwacht marktaandeel.
- **Fab of fabless**: bouw eigen fabs (goedkope wafers, hoge vaste lasten) of koop capaciteit bij een foundry vanaf 1987. Yield verbetert met productie-ervaring.
- **Secties**: geheugen (RAM/NAND, cyclisch), packaging & test, assemblage van eigen apparaten, software, equipment, foundry-diensten, schermen, accu's en cloud.
- **Rechtsvormen**: eenmanszaak, BV, Inc. en beursgenoteerd (IPO), met eigen belasting, krediet en aansprakelijkheid.
- **Eén bedrijf of een holding**: richt dochterbedrijven op met eigen geld, belasting, krediet en faillissementsrisico; verkoop belangen of laat een dochter naar de beurs.
- **Concurrenten** die meegroeien, keuzegebeurtenissen (patentclaim, afwerving), autosave.

## Structuur

- `Core/`: de pure Swift-rekenkern (geen UI). Getest met `swift test`, ook op Linux.
- `App/`: de SwiftUI-app (`NavigationSplitView` op iPad/Mac, tabbalk op iPhone).
- `Tests/CoreTests/`: simulaties met een testspeler die 1971 → 2040 speelt.
- `project.yml`: [XcodeGen](https://github.com/yonaskolb/XcodeGen)-configuratie voor de Xcode-koppeling.

## Openen in Xcode

```sh
brew install xcodegen
cd ChipTycoon
xcodegen            # maakt ChipTycoon.xcodeproj
open ChipTycoon.xcodeproj
```

Kies bovenin het schema **ChipTycoon** en een bestemming: een iPhone, een iPad of **My Mac**. Eén doel bedient alle drie (`supportedDestinations: [iOS, macOS]`, device family 1,2). Stel onder *Signing & Capabilities* je eigen team in om op een echt apparaat te draaien.

De rekenkern los testen:

```sh
cd ChipTycoon
swift test
```

Alternatief zonder XcodeGen: kies in Xcode *File ▸ Open…* en open `Package.swift` voor alleen de kern.
