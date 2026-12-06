import SwiftUI

enum Theme {
    static let accent = Color(red: 0.10, green: 0.82, blue: 0.78)
    static let good = Color.green
    static let bad = Color.red
    static let warn = Color.orange
    static let cardFill = Color.gray.opacity(0.13)
}

/// Kaart met een optionele titel.
struct Card<Content: View>: View {
    var title: String?
    var icon: String?
    @ViewBuilder var content: () -> Content

    init(_ title: String? = nil, icon: String? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.title = title; self.icon = icon; self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title {
                HStack(spacing: 6) {
                    if let icon { Image(systemName: icon).foregroundStyle(Theme.accent) }
                    Text(title).font(.headline)
                    Spacer()
                }
            }
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.cardFill))
    }
}

struct StatTile: View {
    let label: String
    let value: String
    var sub: String? = nil
    var color: Color = .primary

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title3.weight(.semibold)).foregroundStyle(color).minimumScaleFactor(0.6).lineLimit(1)
            if let sub { Text(sub).font(.caption2).foregroundStyle(.secondary) }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.cardFill))
    }
}

struct MeterBar: View {
    var value: Double
    var color: Color = Theme.accent
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.gray.opacity(0.25))
                Capsule().fill(color).frame(width: max(0, min(1, value)) * geo.size.width)
            }
        }
        .frame(height: 8)
    }
}

struct Pill: View {
    let text: String
    var color: Color = Theme.accent
    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(Capsule().fill(color.opacity(0.2)))
            .foregroundStyle(color)
    }
}

struct Row: View {
    let label: String
    let value: String
    var color: Color = .primary
    var body: some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value).foregroundStyle(color).multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
    }
}

/// Een knop met een actielabel en een kostenregel, zichtbaar uitgeschakeld met uitleg.
struct ActionButton: View {
    let title: String
    var detail: String? = nil
    var disabledReason: String? = nil
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Button(action: action) {
                HStack {
                    Text(title)
                    if let detail { Spacer(); Text(detail).foregroundStyle(.secondary) }
                }
            }
            .buttonStyle(.bordered)
            .disabled(disabledReason != nil)
            if let disabledReason {
                Text(disabledReason).font(.caption2).foregroundStyle(.secondary)
            }
        }
    }
}

let grid2 = [GridItem(.adaptive(minimum: 150), spacing: 10)]
let grid3 = [GridItem(.adaptive(minimum: 260), spacing: 12)]
