import SwiftUI

// MARK: - Lang indrukken op een pagina (contextmenu met voorbeeld)
//
// Zoals in Apple Muziek en Apple TV: lang indrukken op een rij of pictogram toont een voorbeeld (het pictogram en de naam van de pagina)
// met "Openen" en wat er bij die pagina handig is. Voor een maandpagina ook "Vorige maand bekijken"; een aanroeper kan extra regels
// meegeven (de Tijdlijn: "Toon in Dag voor dag"). Elke actie loopt via de router, zoals een gewone tik.

/// Een extra regel in het contextmenu: een titel, een symbool en de pagina die hij opent. Met `day` opent Dag voor dag op die dag.
struct PageMenuAction: Identifiable {
    let title: String
    let symbol: String
    let destination: Destination
    var day: Date? = nil
    var id: String { title }
}

extension View {
    /// Lang indrukken toont een voorbeeld van `destination` met "Openen" (en de extra regels). `showsCurrentMonth`: een maandpagina
    /// opent op de huidige maand, zoals een tik op de rij. `open`: wat "Openen" doet als dat meer is dan de pagina openen (de
    /// Tijdlijn opent de maand van het item); dan staat "Vorige maand bekijken" er niet.
    func pageContextMenu(_ destination: Destination, showsCurrentMonth: Bool = false, extra: [PageMenuAction] = [],
                         open: (() -> Void)? = nil) -> some View {
        modifier(PageContextMenuModifier(destination: destination, showsCurrentMonth: showsCurrentMonth, extra: extra, open: open))
    }
}

private struct PageContextMenuModifier: ViewModifier {
    let destination: Destination
    let showsCurrentMonth: Bool
    let extra: [PageMenuAction]
    let open: (() -> Void)?
    @Environment(Router.self) private var router
    @Environment(AppStore.self) private var store

    private var info: PageInfo? { PageCatalog.info(destination) }

    func body(content: Content) -> some View {
        content.contextMenu {
            PageMenuItems(destination: destination, showsCurrentMonth: showsCurrentMonth, extra: extra, open: open,
                          router: router, store: store)
        } preview: {
            PageMenuPreview(symbol: info?.symbol ?? Breadcrumbs.symbol(of: destination),
                            hue: info?.hue ?? .olive,
                            title: info?.title ?? Breadcrumbs.title(of: destination, data: store.data))
        }
    }
}

/// De regels van het menu: "Openen", bij een maandpagina "Vorige maand bekijken", en de extra regels. Router en gegevens komen als
/// waarde binnen, want iOS toont een menu los van de pagina.
struct PageMenuItems: View {
    let destination: Destination
    let showsCurrentMonth: Bool
    var extra: [PageMenuAction] = []
    var open: (() -> Void)? = nil
    let router: Router
    let store: AppStore

    private var isMonthPage: Bool {
        open == nil && PageCatalog.info(destination)?.section == .month && destination != .flow
    }

    var body: some View {
        Button {
            if let open {
                open()
                return
            }
            if showsCurrentMonth { router.showCurrentMonth(store.now) }
            router.open(destination)
        } label: {
            Label("Openen", systemImage: "arrow.up.forward.square")
        }
        if isMonthPage {
            Button {
                router.showMonth(store.now.adding(-1))
                router.open(destination)
            } label: {
                Label("Vorige maand bekijken", systemImage: "calendar.badge.minus")
            }
        }
        ForEach(extra) { action in
            Button {
                if let day = action.day {
                    router.showDay(day)
                } else {
                    router.showCurrentMonth(store.now)
                }
                router.open(action.destination)
            } label: {
                Label(action.title, systemImage: action.symbol)
            }
        }
    }
}

/// Het voorbeeld bij lang indrukken: het pictogram en de naam van de pagina, zoals de kop van die pagina. iOS toont het
/// voorbeeld los van de pagina, zonder `AppStore` en `Router` in de omgeving: lees die hier niet (dan stopt de app), geef waarden mee.
private struct PageMenuPreview: View {
    let symbol: String
    let hue: TileHue
    let title: String

    var body: some View {
        VStack(spacing: 12) {
            ArtworkTile(symbol: symbol, hue: hue, size: .row)
                .scaleEffect(1.6)
                .padding(.vertical, 12)
            Text(title)
                .font(.headline)
                .foregroundStyle(.primary)
        }
        .padding(24)
        .frame(width: 240)
        .background(Theme.card)
    }
}
