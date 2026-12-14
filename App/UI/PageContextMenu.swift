import SwiftUI

// MARK: - Lang indrukken op een pagina (contextmenu met voorbeeld)
//
// Zoals in Apple Muziek en Apple TV: lang indrukken op een rij of pictogram toont een voorbeeld (het pictogram en de naam van de pagina)
// met "Openen" en wat er bij die pagina handig is. Voor een maandpagina ook "Vorige maand bekijken"; een aanroeper kan extra regels
// meegeven (de Tijdlijn: "Toon in Dag voor dag"). Elke actie loopt via de router, zoals een gewone tik.

/// Een extra regel in het contextmenu: een titel, een symbool en de pagina die hij opent.
struct PageMenuAction: Identifiable {
    let title: String
    let symbol: String
    let destination: Destination
    var id: String { title }
}

extension View {
    /// Lang indrukken toont een voorbeeld van `destination` met "Openen" (en de extra regels). `showsCurrentMonth`: een maandpagina
    /// opent op de huidige maand, zoals een tik op de rij.
    func pageContextMenu(_ destination: Destination, showsCurrentMonth: Bool = false, extra: [PageMenuAction] = []) -> some View {
        modifier(PageContextMenuModifier(destination: destination, showsCurrentMonth: showsCurrentMonth, extra: extra))
    }
}

private struct PageContextMenuModifier: ViewModifier {
    let destination: Destination
    let showsCurrentMonth: Bool
    let extra: [PageMenuAction]
    @Environment(Router.self) private var router
    @Environment(AppStore.self) private var store

    private var isMonthPage: Bool {
        PageCatalog.info(destination)?.section == .month && destination != .flow
    }

    func body(content: Content) -> some View {
        content.contextMenu {
            Button {
                if showsCurrentMonth { router.showCurrentMonth(store.now) }
                router.open(destination)
            } label: {
                Label("Openen", systemImage: "arrow.up.forward.square")
            }
            if isMonthPage {
                Button {
                    router.showCurrentMonth(store.now)
                    router.focusMonth = store.now.adding(-1)
                    router.open(destination)
                } label: {
                    Label("Vorige maand bekijken", systemImage: "calendar.badge.minus")
                }
            }
            ForEach(extra) { action in
                Button {
                    router.showCurrentMonth(store.now)
                    router.open(action.destination)
                } label: {
                    Label(action.title, systemImage: action.symbol)
                }
            }
        } preview: {
            PageMenuPreview(destination: destination)
        }
    }
}

/// Het voorbeeld bij lang indrukken: het pictogram en de naam van de pagina, zoals de kop van die pagina.
private struct PageMenuPreview: View {
    let destination: Destination
    @Environment(AppStore.self) private var store

    var body: some View {
        let info = PageCatalog.info(destination)
        VStack(spacing: 12) {
            ArtworkTile(symbol: info?.symbol ?? Breadcrumbs.symbol(of: destination), hue: info?.hue ?? .olive, size: .row)
                .scaleEffect(1.6)
                .padding(.vertical, 12)
            Text(info?.title ?? Breadcrumbs.title(of: destination, data: store.data))
                .font(.headline)
                .foregroundStyle(.primary)
        }
        .padding(24)
        .frame(width: 240)
        .background(Theme.card)
    }
}
