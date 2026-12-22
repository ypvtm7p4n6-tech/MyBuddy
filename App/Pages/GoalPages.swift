import SwiftUI

// MARK: - Haalbaarheid in woorden en kleur

private extension GoalOutlook {
    /// Korte tekst voor een kaart of rij.
    var label: String {
        switch self {
        case .notSet: return "Nog geen doelbedrag"
        case .reached: return "Bereikt"
        case .onTrack(let months): return "Op schema, over \(Fmt.duration(months: months))"
        case .behind(let months): return "Loopt achter, over \(Fmt.duration(months: months))"
        case .reachable(let months): return "Over \(Fmt.duration(months: months))"
        case .unreachable: return "Niet haalbaar"
        }
    }

    /// De kleur van de tekst; de woorden in `label` dragen de betekenis, de kleur versterkt hem.
    var color: Color {
        switch self {
        case .notSet: return Theme.textSecondary
        case .reached, .onTrack: return Theme.positive
        case .behind: return Theme.warning
        case .reachable: return Theme.accent
        case .unreachable: return Theme.negative
        }
    }
}

// MARK: - De pagina Doelen

/// Wat het blad "Nieuw doel" of "Doel bewerken" moet laten zien.
private struct GoalSheetItem: Identifiable {
    let goal: LifeGoal
    let isNew: Bool
    var id: UUID { goal.id }
}

/// Al je doelen als lijst in de stijl van de Bibliotheek: een rij met een mosterdkleurige tegel, de naam, de haalbaarheid, het
/// percentage en de voortgang. Een rij opent het doel (een albumpagina); vegen (of het contextmenu) bewerkt of verwijdert het.
/// Eronder staan de rijen Spaardoel berekenen en Noodbuffer. Een nieuw doel staat achter de plus in de werkbalk.
struct GoalsPage: View {
    @Environment(AppStore.self) private var store
    @Environment(Router.self) private var router
    @State private var sheetItem: GoalSheetItem?

    var body: some View {
        let d = store.data
        ListScaffold(title: "Doelen") {
            if d.goals.isEmpty {
                emptySections
            } else {
                goalsSection(d)
                calculatorSection
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    addMenuItems
                } label: {
                    Label("Toevoegen", systemImage: "plus")
                }
                .help("Toevoegen")
            }
        }
        .sheet(item: $sheetItem) { item in
            GoalEditSheet(goal: item.goal, isNew: item.isNew)
        }
    }

    // MARK: Onderdelen

    private func goalsSection(_ d: FinanceData) -> some View {
        Section {
            ForEach(d.goals) { goal in
                GoalListRow(goal: goal,
                            analysis: d.analyze(goal, current: store.now, today: store.today),
                            onEdit: { sheetItem = GoalSheetItem(goal: goal, isNew: false) },
                            onDelete: { deleteGoal(goal.id) })
            }
        }
    }

    /// De twee rekenhulpen bij doelen: altijd bereikbaar, ook als je al doelen hebt.
    private var calculatorSection: some View {
        Section {
            MediaRow(symbol: "function", hue: .mustard, title: "Spaardoel berekenen",
                     subtitle: "Hoeveel per maand, of wanneer ben je klaar?", destination: .savingsGoal)
            MediaRow(symbol: "shield.lefthalf.filled", hue: .mustard, title: "Noodbuffer",
                     subtitle: "Hoeveel geld houd je achter de hand?", destination: .buffer)
        }
    }

    /// Zonder doelen: uitleg en een volgende stap per soort doel.
    @ViewBuilder
    private var emptySections: some View {
        Section {
            EmptyHint(symbol: "flag.checkered", title: "Wat wil je bereiken?",
                      message: "Met pensioen, een vakantie, parttime werken of iets eigens. De app rekent uit wat je nodig hebt en hoe lang het duurt.")
        }
        Section {
            ForEach(GoalKind.allCases) { kind in
                GoalKindRow(kind: kind) { startGoal(kind) }
            }
        } header: {
            SectionHeader("Nieuw doel")
        }
        calculatorSection
    }

    /// Het menu achter de plus: een nieuw doel per soort, dan de twee rekenhulpen.
    @ViewBuilder
    private var addMenuItems: some View {
        Section("Nieuw doel") {
            ForEach(GoalKind.allCases) { kind in
                Button {
                    startGoal(kind)
                } label: {
                    Label(kind.title, systemImage: kind.symbol)
                }
            }
        }
        Section {
            Button {
                router.open(.savingsGoal)
            } label: {
                Label("Spaardoel berekenen", systemImage: "function")
            }
            Button {
                router.open(.buffer)
            } label: {
                Label("Noodbuffer", systemImage: "shield.lefthalf.filled")
            }
        }
    }

    private func startGoal(_ kind: GoalKind) {
        sheetItem = GoalSheetItem(goal: store.data.goalTemplate(kind), isNew: true)
    }

    private func deleteGoal(_ id: UUID) {
        store.mutate { $0.deleteGoal(id) }
    }
}

/// Een soort doel in de lege staat: de tegel en de naam van de soort. Een tik begint een nieuw doel van die soort.
private struct GoalKindRow: View {
    let kind: GoalKind
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            MediaRowLabel(symbol: kind.symbol, hue: .mustard, title: kind.title)
        }
        #if os(macOS)
        .buttonStyle(.plain)
        #endif
    }
}

/// Eén doel in de lijst: tegel, naam, haalbaarheid, percentage en voortgang (`MediaRowLabel`). De bevestiging van het
/// verwijderen hangt aan de rij zelf.
private struct GoalListRow: View {
    let goal: LifeGoal
    let analysis: GoalAnalysis
    let onEdit: () -> Void
    let onDelete: () -> Void
    @Environment(Router.self) private var router
    @State private var confirmDelete = false

    private var hasTarget: Bool { analysis.outlook != .notSet }
    private var percentText: String { Fmt.percent(min(analysis.progress, 9.99), digits: 0) }

    var body: some View {
        Button {
            router.open(.goal(goal.id))
        } label: {
            MediaRowLabel(symbol: goal.kind.symbol, hue: .mustard, title: goal.name,
                          subtitle: analysis.outlook.label,
                          value: hasTarget ? percentText : nil,
                          progress: hasTarget ? analysis.progress : nil,
                          showsChevron: true)
        }
        #if os(macOS)
        .buttonStyle(.plain)
        #endif
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(hasTarget ? "\(goal.name), \(goal.kind.title), \(percentText) bereikt" : "\(goal.name), \(goal.kind.title)")
        .accessibilityValue(analysis.outlook.label)
        .accessibilityAddTraits(.isLink)
        .rowActions(edit: onEdit, delete: { confirmDelete = true })
        .confirmationDialog("Dit doel verwijderen?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Verwijder \(goal.name)", role: .destructive) { onDelete() }
        }
    }
}

// MARK: - Eén doel

/// Een albumpagina: bovenaan de kop (`AlbumHeader`) met een tegel in de kleur van het doel, het benodigde bedrag, de voortgang
/// en de pillen Bewerken en Versnellers; daaronder de haalbaarheid, hoe het is berekend, de versnellers en wat is toegepast.
/// "Bewerken" staat ook in de werkbalk; verwijderen onderaan, met een bevestiging aan de knop zelf.
struct GoalDetailPage: View {
    let goalID: UUID
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var showEdit = false
    @State private var confirmDelete = false

    /// Het anker voor de pil Versnellers: de sectie met de versnellers van dit doel.
    private static let acceleratorsAnchor = "goal-accelerators"

    var body: some View {
        if let goal = store.data.goal(goalID) {
            content(goal)
        } else {
            PageScaffold(title: "Doel") {
                EmptyHint(symbol: "questionmark.folder", title: "Dit doel bestaat niet meer")
            }
            .environment(\.backdropHue, .mustard)
        }
    }

    @ViewBuilder
    private func content(_ goal: LifeGoal) -> some View {
        let d = store.data
        let a = d.analyze(goal, current: store.now, today: store.today)

        // Zonder eigen marge: de kop heeft zijn eigen marge, de kaarten krijgen die van de pagina.
        PageScaffold(title: goal.name, fullBleed: true) {
            ScrollViewReader { proxy in
                VStack(spacing: Theme.pageSpacing) {
                    albumHeader(goal, a, proxy: proxy)
                    cards(goal, a, data: d)
                        .scenePadding(.horizontal)
                }
                .frame(maxWidth: Theme.readableWidth)
            }
        }
        .environment(\.backdropHue, .mustard)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Bewerken") { showEdit = true }
            }
        }
        .sheet(isPresented: $showEdit) { GoalEditSheet(goal: goal, isNew: false) }
    }

    // MARK: Blokken

    private func albumHeader(_ goal: LifeGoal, _ a: GoalAnalysis, proxy: ScrollViewProxy) -> some View {
        let hasTarget = a.outlook != .notSet
        let capped = min(a.progress, 9.99)
        var facts: [String] = []
        if hasTarget {
            facts.append("\(Fmt.percent(capped, digits: 0)) bereikt")
        }
        facts.append("Nu \(Fmt.euro(a.inputs.start))")
        return AlbumHeader(symbol: goal.kind.symbol, hue: .mustard, title: goal.name,
                           subtitle: goal.name == goal.kind.title ? nil : goal.kind.title,
                           figureLabel: "Benodigd", figure: a.inputs.target,
                           progress: hasTarget ? capped : nil, progressLabel: "Voortgang van dit doel",
                           facts: facts) {
            PillButton("Bewerken", symbol: "pencil", style: .prominent) { showEdit = true }
            PillButton("Versnellers", symbol: "bolt") { scrollToAccelerators(proxy) }
        }
    }

    /// De kaarten onder de kop: wat de kop niet zegt (wanneer je het haalt), hoe het is berekend, de versnellers en verwijderen.
    private func cards(_ goal: LifeGoal, _ a: GoalAnalysis, data d: FinanceData) -> some View {
        VStack(spacing: Theme.pageSpacing) {
            reachCard(goal, a)
            calculationCard(goal, a, data: d)
            AcceleratorsSection(goal: goal)
                .id(Self.acceleratorsAnchor)
            deleteButton(goal)
        }
    }

    private func reachCard(_ goal: LifeGoal, _ a: GoalAnalysis) -> some View {
        Card(title: "Haalbaarheid", symbol: "flag.checkered", domain: .goals) {
            reachText(goal, a)
            deadlineText(goal, a)
        }
    }

    private func calculationCard(_ goal: LifeGoal, _ a: GoalAnalysis, data d: FinanceData) -> some View {
        Card(title: "Zo is het berekend", symbol: "function", domain: .tools) {
            PlanningFootnote(explanation(goal, a))
            FigureRow {
                StatTile(title: "Bron", value: a.inputs.sourceName)
                StatTile(title: "Inleg per maand", value: Fmt.euro(a.inputs.monthly))
                StatTile(title: "Rendement per jaar", value: Fmt.percent(a.inputs.nominalReturn))
                StatTile(title: goal.inflationAdjusted ? "Reëel rendement" : "Gebruikt rendement",
                         value: Fmt.percent(a.inputs.effectiveReturn))
            }
            // Een doel uit meer spaarpotten: welke, op de volgorde van het doel.
            if let sources = potSourceLine(goal, data: d) {
                PlanningFootnote(sources)
            }
            // Een doel kijkt vooruit: bij een salaris om de zoveel weken of dagen rekent het met een gemiddelde maand
            // (een maand met twee uitbetalingen is geen maat voor "elke maand"). Zeg dat.
            if !d.salary.isMonthly, !isCustomFunding(goal) {
                PlanningFootnote("Je salaris komt niet elke maand even vaak binnen. Daarom rekent dit doel met een gemiddelde maand.")
            }
        }
    }

    /// "Uit Vakantie en Reis" bij een doel uit meer dan één bestaande spaarpot; anders niets (één pot staat al bij "Bron").
    private func potSourceLine(_ goal: LifeGoal, data d: FinanceData) -> String? {
        let names = goal.fundingPotIDs.compactMap { d.pot($0)?.name }
        return names.count > 1 ? GoalPotsText.sourceLine(potNames: names) : nil
    }

    private func deleteButton(_ goal: LifeGoal) -> some View {
        ActionButton(title: "Doel verwijderen", symbol: "trash", role: .destructive) {
            confirmDelete = true
        }
        .confirmationDialog("Dit doel verwijderen?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Verwijder \(goal.name)", role: .destructive) {
                let id = goal.id
                store.mutate { $0.deleteGoal(id) }
                dismiss()
            }
        }
    }

    /// Scrolt naar de versnellers van dit doel, zonder animatie (dus ook goed bij Verlaag beweging).
    private func scrollToAccelerators(_ proxy: ScrollViewProxy) {
        proxy.scrollTo(Self.acceleratorsAnchor, anchor: .top)
    }

    // MARK: Teksten

    @ViewBuilder
    private func reachText(_ goal: LifeGoal, _ a: GoalAnalysis) -> some View {
        if a.outlook == .notSet {
            Label("Er is nog geen doelbedrag. Bewerk het doel, dan zie je hoe lang het duurt.", systemImage: "pencil")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
        } else if let months = a.monthsToGoal {
            if months == 0 {
                Label("Je hebt dit doel al bereikt.", systemImage: "checkmark.seal.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.positive)
            } else {
                VStack(alignment: .leading, spacing: 3) {
                    Label("Bij je huidige inleg haal je dit over \(Fmt.duration(months: months)).", systemImage: "flag.checkered")
                        .font(.subheadline.weight(.semibold))
                    if let month = a.reachMonth {
                        PlanningFootnote(reachSentence(month: month, age: a.reachAge))
                    }
                }
            }
        } else {
            Label("Met je huidige inleg en rendement haal je dit niet binnen 100 jaar. Kijk bij de versnellers hieronder.",
                  systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.negative)
        }
    }

    /// "Dat is in oktober 2040, als je ongeveer 61 jaar bent."
    private func reachSentence(month: YearMonth, age: Double?) -> String {
        var text = "Dat is in \(Fmt.month(month))"
        if let age {
            let years = SafeInt.clamped(age.rounded(.down), to: 0...150)
            text += ", als je ongeveer \(years) jaar bent"
        }
        return text + "."
    }

    @ViewBuilder
    private func deadlineText(_ goal: LifeGoal, _ a: GoalAnalysis) -> some View {
        if let date = goal.targetDate, let until = a.monthsUntilDeadline, a.outlook != .notSet {
            VStack(alignment: .leading, spacing: 3) {
                if until <= 0 {
                    PlanningFootnote("Je streefdatum (\(Fmt.date(date))) is verstreken.")
                } else {
                    Label("Streefdatum \(Fmt.month(YearMonth(date: date))): \(a.onTrack == true ? "je ligt op schema" : "je loopt achter").",
                          systemImage: a.onTrack == true ? "checkmark.circle.fill" : "clock.badge.exclamationmark")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(a.onTrack == true ? Theme.positive : Theme.warning)
                    // Naar boven afgerond, zodat het getoonde bedrag de streefdatum zeker haalt.
                    if let needed = a.requiredMonthlyForDeadlineWhole {
                        PlanningFootnote("Om op tijd te zijn heb je \(Fmt.euro(needed)) per maand nodig; nu is dat \(Fmt.euro(a.inputs.monthly)).")
                    }
                }
            }
        }
    }

    /// Is het doel gefinancierd met eigen waarden (dan speelt je salarisschema geen rol)?
    private func isCustomFunding(_ goal: LifeGoal) -> Bool {
        if case .custom = goal.funding { return true }
        return false
    }

    /// De uitleg bij het benodigde bedrag. Het uitgerekende bedrag zelf komt altijd uit de rekenmotor (`a.inputs.target`), zodat
    /// de tekst en het getal bovenaan hetzelfde zeggen.
    private func explanation(_ goal: LifeGoal, _ a: GoalAnalysis) -> String {
        let d = store.data
        switch goal.kind {
        case .retirement:
            return "(\(Fmt.euro(goal.monthlySpending)) − \(Fmt.euro(goal.otherMonthlyIncome))) × 12 ÷ \(Fmt.percent(goal.withdrawalRate)) = \(Fmt.euro(a.inputs.target)). Zo veel kapitaal heb je nodig om elke maand op te nemen zonder dat het opraakt (de opnameregel)."
        case .partTime:
            // Het inkomensverlies is een schatting: bij een salaris om de zoveel weken of dagen een gemiddelde maand.
            let gap = d.monthlyIncomeGap(for: goal, in: store.now)
            let average = d.salary.isMonthly ? "" : "gemiddeld "
            if let years = goal.partTimeYears, years > 0 {
                return "Je mist \(average)\(Fmt.euro(gap)) per maand als je \(Fmt.input(goal.hoursFrom > 0 ? goal.hoursFrom : d.salarySettings(in: store.now).hoursPerWeek)) in plaats van \(Fmt.input(goal.hoursTo)) uur werkt. Voor \(years) jaar heb je daarvoor \(Fmt.euro(a.inputs.target)) nodig."
            }
            // Wat je zelf nog aan inkomsten hebt gaat van het verlies af (zoals de rekenmotor het doet).
            let formula = goal.otherMonthlyIncome > 0
                ? "(\(Fmt.euro(gap)) − \(Fmt.euro(goal.otherMonthlyIncome))) × 12 ÷ \(Fmt.percent(goal.withdrawalRate))"
                : "\(Fmt.euro(gap)) × 12 ÷ \(Fmt.percent(goal.withdrawalRate))"
            return "Je mist \(average)\(Fmt.euro(gap)) per maand als je \(Fmt.input(goal.hoursTo)) uur werkt. Zonder einddatum heb je \(Fmt.euro(a.inputs.target)) nodig (\(formula))."
        case .vacation, .custom:
            return "Het doelbedrag is \(Fmt.euro(goal.targetAmount))."
        }
    }
}

// MARK: - Doel maken of bewerken

struct GoalEditSheet: View {
    let isNew: Bool

    enum Funding: String, CaseIterable, Identifiable {
        case portfolio, pot, custom
        var id: String { rawValue }
        var title: String {
            switch self {
            case .portfolio: return "Beleggingen"
            case .pot: return GoalPotsText.pickerTitle
            case .custom: return "Eigen waarden"
            }
        }
    }

    @Environment(AppStore.self) private var store
    /// Het doel zoals het het blad binnenkwam: daarmee zie je of er iets is veranderd (`hasChanges`).
    private let original: LifeGoal
    @State private var g: LifeGoal
    @State private var funding: Funding = .portfolio
    /// De spaarpotten van het doel, op de volgorde waarin ze zijn gekozen: de eerste is de pot waar versnellers op werken.
    @State private var potIDs: [UUID] = []
    @State private var customStart = 0.0
    @State private var customMonthly = 0.0
    @State private var customReturn = 0.05

    init(goal: LifeGoal, isNew: Bool) {
        self.isNew = isNew
        self.original = goal
        _g = State(initialValue: goal)
        switch goal.funding {
        case .portfolio:
            break
        case .pot:
            _funding = State(initialValue: .pot)
            _potIDs = State(initialValue: goal.fundingPotIDs)
        case .custom(let s, let m, let r):
            _funding = State(initialValue: .custom)
            _customStart = State(initialValue: s)
            _customMonthly = State(initialValue: m)
            _customReturn = State(initialValue: r)
        }
    }

    private var ageBinding: Binding<Double?> {
        Binding(get: { g.currentAge.map { Double($0) } },
                set: { g.currentAge = $0.map { SafeInt.clamped($0, to: 0...150) } })
    }

    private var yearsBinding: Binding<Double?> {
        Binding(get: { g.partTimeYears.map { Double($0) } },
                set: { g.partTimeYears = $0.map { SafeInt.clamped($0, to: 1...150) } })
    }

    private var gapBinding: Binding<Double?> {
        Binding(get: { g.monthlyGapOverride }, set: { g.monthlyGapOverride = $0 })
    }

    /// Het doel zoals het bewaard zou worden (zonder de naam bij te snijden).
    private func builtGoal() -> LifeGoal {
        var out = g
        switch funding {
        case .portfolio:
            out.setFundingPots([])
        case .pot:
            out.setFundingPots(potIDs)
        case .custom:
            out.setFundingPots([])
            out.funding = .custom(start: customStart, monthly: customMonthly, annualReturn: customReturn)
        }
        return out
    }

    /// De gekozen spaarpotten die nog bestaan.
    private var chosenPots: [Pot] {
        potIDs.compactMap { store.data.pot($0) }
    }

    /// Met Spaarpotten als bron is er minstens één bestaande spaarpot nodig.
    private var fundingIsValid: Bool {
        funding != .pot || !chosenPots.isEmpty
    }

    private var hasChanges: Bool { builtGoal() != original }

    var body: some View {
        SheetScaffold(title: isNew ? "Nieuw doel" : "Doel bewerken",
                      canSave: !g.name.trimmingCharacters(in: .whitespaces).isEmpty && fundingIsValid,
                      hasChanges: hasChanges,
                      onSave: { save() }) {
            Section("Naam") {
                TextField("Naam van je doel", text: $g.name)
            }

            kindSection

            Section {
                OptionalDateRow(title: "Ik wil het halen voor", date: $g.targetDate)
            } header: {
                Text("Streefdatum")
            } footer: {
                Text("Met een datum laat de app zien hoeveel je per maand nodig hebt.")
            }

            fundingSection
            if funding == .pot {
                potsSection
            }
        }
        .onChange(of: funding) { _, newValue in
            // Kies je Spaarpotten, dan staat de eerste spaarpot alvast aan.
            if newValue == .pot, potIDs.isEmpty, let first = store.data.pots.first?.id { potIDs = [first] }
        }
    }

    /// De velden die bij de soort doel horen.
    @ViewBuilder
    private var kindSection: some View {
        switch g.kind {
        case .retirement:
            Section {
                NumberRow(title: "Gewenst netto per maand", value: $g.monthlySpending)
                NumberRow(title: "AOW en pensioen per maand", value: $g.otherMonthlyIncome)
                NumberRow(title: "Opnamepercentage", value: $g.withdrawalRate, unit: .percent, maxDigits: 2)
                OptionalNumberRow(title: "Ik ken mijn leeftijd", value: ageBinding, unit: .plain("jaar"), defaultValue: 35)
            } header: {
                Text("Met pensioen")
            } footer: {
                Text("Bedragen in euro's van vandaag. Het opnamepercentage is het deel van je kapitaal dat je per jaar opneemt. Met 4% heb je 25 keer je jaarlijkse uitgaven nodig.")
            }
        case .partTime:
            Section {
                NumberRow(title: "Uren per week nu", value: $g.hoursFrom, unit: .plain("uur"), maxDigits: 1)
                NumberRow(title: "Uren per week straks", value: $g.hoursTo, unit: .plain("uur"), maxDigits: 1)
                OptionalNumberRow(title: "Inkomensverlies zelf invullen", value: gapBinding, defaultValue: 500)
                OptionalNumberRow(title: "Maar een aantal jaren", value: yearsBinding, unit: .plain("jaar"), defaultValue: 10)
                NumberRow(title: "Andere inkomsten per maand", value: $g.otherMonthlyIncome)
                NumberRow(title: "Opnamepercentage", value: $g.withdrawalRate, unit: .percent, maxDigits: 2)
                OptionalNumberRow(title: "Ik ken mijn leeftijd", value: ageBinding, unit: .plain("jaar"), defaultValue: 35)
            } header: {
                Text("Parttime werken")
            } footer: {
                Text("Het inkomensverlies wordt uit je salaris berekend, tenzij je het zelf invult. Zonder aantal jaren rekent de app met het opnamepercentage.")
            }
        case .vacation, .custom:
            Section("Doel") {
                NumberRow(title: "Doelbedrag", value: $g.targetAmount)
            }
        }
    }

    /// Waaruit het doel wordt gefinancierd.
    private var fundingSection: some View {
        Section {
            Picker("Waaruit?", selection: $funding) {
                ForEach(Funding.allCases) { Text($0.title).tag($0) }
            }
            switch funding {
            case .portfolio, .pot:
                // De spaarpotten staan in een eigen sectie hieronder (`potsSection`).
                EmptyView()
            case .custom:
                NumberRow(title: "Startbedrag", value: $customStart)
                NumberRow(title: "Inleg per maand", value: $customMonthly)
                NumberRow(title: "Rendement per jaar", value: $customReturn, unit: .percent, maxDigits: 2)
            }
            Toggle("In koopkracht van vandaag", isOn: $g.inflationAdjusted)
        } header: {
            Text("Rekenen met")
        } footer: {
            Text("Beleggingen gebruikt de waarde van je beleggingen, je inleg en het verwachte rendement. Koopkracht van vandaag houdt rekening met inflatie.")
        }
    }

    /// De keuze van de spaarpotten van het doel: een schakelaar per spaarpot, op de volgorde van de spaarpotten. Een pot die ook een
    /// ander doel voedt zegt dat; zonder pot staat er wat je moet doen.
    private var potsSection: some View {
        Section {
            if store.data.pots.isEmpty {
                Text("Je hebt nog geen spaarpotten.").foregroundStyle(Theme.textSecondary)
            } else {
                ForEach(store.data.pots) { pot in
                    Toggle(pot.name, isOn: potBinding(pot.id))
                    if potIDs.contains(pot.id), let warning = GoalPotsText.sharedWarning(otherGoalNames: otherGoalNames(usingPot: pot.id)) {
                        MonthWarningLine(text: warning)
                    }
                }
                if chosenPots.isEmpty {
                    MonthWarningLine(text: GoalPotsText.needsOnePot)
                }
            }
        } header: {
            Text(GoalPotsText.pickerTitle)
        } footer: {
            Text(GoalPotsText.pickerFooter)
        }
    }

    /// Aan: de pot komt achteraan bij de gekozen potten (de eerste blijft de eerste). Uit: hij gaat eruit.
    private func potBinding(_ id: UUID) -> Binding<Bool> {
        Binding(
            get: { potIDs.contains(id) },
            set: { on in
                if on {
                    if !potIDs.contains(id) { potIDs.append(id) }
                } else {
                    potIDs.removeAll { $0 == id }
                }
            }
        )
    }

    /// De namen van de andere doelen die uit deze spaarpot putten.
    private func otherGoalNames(usingPot id: UUID) -> [String] {
        store.data.goals(usingPot: id).filter { $0.id != g.id }.map { $0.name }
    }

    private func save() {
        var out = builtGoal()
        out.name = g.name.trimmingCharacters(in: .whitespaces)
        let result = out
        let creating = isNew
        store.mutate { data in
            if creating { data.addGoal(result) } else { data.updateGoal(result) }
        }
    }
}
