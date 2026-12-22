import SwiftUI

/// De rij bovenaan de Bibliotheek, zoals de "chapter nav" van apple.com/iphone: elke pagina als klein pictogram met een korte naam in
/// één horizontale rij, zodat je de hele Bibliotheek in één blik ziet en met één tik ergens bent. De pagina's, namen, symbolen en
/// tinten komen uit `PageCatalog` (dezelfde als de rijen eronder); een maandpagina opent op de huidige maand.
struct LibraryChapterNav: View {
    @Environment(AppStore.self) private var store
    @Environment(Router.self) private var router
    /// Groeit mee met Dynamic Type (98 punt bij de standaardgrootte).
    @ScaledMetric(relativeTo: .caption) private var labelWidth: CGFloat = 98

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 14) {
                ForEach(PageCatalog.library) { info in
                    icon(info)
                }
            }
            .padding(.vertical, 4)
            .padding(.horizontal, 2)
        }
        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Alle pagina's")
    }

    /// Eén pictogram: een tik opent de pagina, lang indrukken toont het menu van die pagina. In een lijst toont iOS bij `contextMenu`
    /// één menu voor de hele rij (altijd dat van het eerste pictogram); een `Menu` met een hoofdactie hoort bij het pictogram zelf.
    @ViewBuilder
    private func icon(_ info: PageInfo) -> some View {
        #if os(iOS)
        Menu {
            PageMenuItems(destination: info.destination, showsCurrentMonth: info.section == .month, router: router, store: store)
        } label: {
            iconLabel(info)
        } primaryAction: {
            open(info)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .accessibilityLabel(info.title)
        .accessibilityAddTraits(.isLink)
        #else
        Button { open(info) } label: { iconLabel(info) }
            .buttonStyle(.plain)
            .pageContextMenu(info.destination, showsCurrentMonth: info.section == .month)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(info.title)
            .accessibilityAddTraits(.isLink)
        #endif
    }

    private func open(_ info: PageInfo) {
        if info.section == .month { router.showCurrentMonth(store.now) }
        router.open(info.destination)
    }

    private func iconLabel(_ info: PageInfo) -> some View {
        VStack(spacing: 6) {
            ArtworkTile(symbol: info.symbol, hue: info.hue, size: .row)
            // Breed genoeg voor het langste woord ("Maandoverzicht"), zodat een naam nooit midden in een woord afbreekt; bij grote
            // tekst groeit het vakje mee.
            Text(info.title)
                .font(.caption)
                .foregroundStyle(.primary)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(width: labelWidth)
        }
        .frame(minHeight: Theme.minTapTarget)
        .contentShape(Rectangle())
    }
}
