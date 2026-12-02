import FieldGuideKit
import SwiftUI

/// A facet's few values as pills with their counts, each chosen or not.
struct FacetPills: View {
    @Environment(CatalogStore.self) private var store
    let facet: Facet
    let values: [String]

    var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(values, id: \.self) { value in
                let isChosen = store.query.chosen[facet]?.contains(value) ?? false
                Pill(value: value, count: store.options.count(of: value, in: facet), isChosen: isChosen) {
                    store.toggle(value, of: facet)
                }
            }
        }
    }
}

/// A value with its count; a chosen one is filled with the accent color.
private struct Pill: View {
    let value: String
    let count: Int
    let isChosen: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 4) {
                Text(value)
                Text(count.formatted()).opacity(0.7)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .foregroundStyle(isChosen ? .white : .primary)
            .background(isChosen ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary), in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

/// A facet's values in a menu, the chosen ones checked; its label says which are chosen.
struct FacetMenu: View {
    @Environment(CatalogStore.self) private var store
    let facet: Facet
    let values: [String]

    var body: some View {
        Menu {
            ForEach(values, id: \.self) { value in
                Toggle(isOn: Binding(get: { store.query.chosen[facet]?.contains(value) ?? false },
                                     set: { _ in store.toggle(value, of: facet) })) {
                    Text("\(value) (\(store.options.count(of: value, in: facet).formatted()))")
                }
            }
        } label: {
            FilterMenuLabel(text: FacetMenu.label(chosen: store.query.chosen[facet] ?? []))
        }
        .filterMenuStyle()
        .frame(maxWidth: 200, alignment: .trailing)
        .keepsMenuOpen()
        .accessibilityLabel(facet.title)
        .accessibilityValue(FacetMenu.label(chosen: store.query.chosen[facet] ?? []))
    }

    /// "Any" while nothing is chosen, the value when one is, else how many.
    static func label(chosen: Set<String>) -> String {
        switch chosen.count {
        case 0: "Any"
        case 1: chosen.first ?? "Any"
        default: "\(chosen.count) Chosen"
        }
    }
}

/// A filter menu's label, drawn like the pills: the system's menu button took the popover's colors only after a
/// choice, and was white until then.
struct FilterMenuLabel: View {
    let text: String

    var body: some View {
        HStack(spacing: 4) {
            Text(text).lineLimit(1).truncationMode(.middle)
            Image(systemName: "chevron.up.chevron.down").font(.caption2.weight(.semibold)).opacity(0.7)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(.quaternary, in: Capsule())
        .contentShape(Capsule())
    }
}

extension View {
    /// A menu that shows only its label, as the filters draw it.
    func filterMenuStyle() -> some View {
        menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
    }

    /// iOS closes a menu after each choice otherwise; the Mac's menus close anyway.
    fileprivate func keepsMenuOpen() -> some View {
        #if os(iOS)
        menuActionDismissBehavior(.disabled)
        #else
        self
        #endif
    }
}

extension CatalogStore {
    /// Chooses a value of a facet, or unchooses it.
    func toggle(_ value: String, of facet: Facet) {
        var chosen = query.chosen[facet] ?? []
        if chosen.remove(value) == nil { chosen.insert(value) }
        query.chosen[facet] = chosen
    }
}

/// Lays its views out in rows, starting a new row when one is full. A view wider than a row gets the row's width.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let available = proposal.width ?? .infinity
        let rows = rows(of: subviews, width: available)
        let width = min(rows.map { $0.width }.max() ?? 0, available)
        let height = rows.map { $0.height }.reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var top = bounds.minY
        for row in rows(of: subviews, width: bounds.width) {
            var left = bounds.minX
            for index in row.indices {
                let size = Self.size(of: subviews[index], width: bounds.width)
                subviews[index].place(at: CGPoint(x: left, y: top), proposal: ProposedViewSize(size))
                left += size.width + spacing
            }
            top += row.height + spacing
        }
    }

    /// A view's own size, or the row's width when it is wider.
    private static func size(of subview: LayoutSubview, width: CGFloat) -> CGSize {
        let ideal = subview.sizeThatFits(.unspecified)
        guard ideal.width > width else { return ideal }
        return subview.sizeThatFits(ProposedViewSize(width: width, height: nil))
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func rows(of subviews: Subviews, width: CGFloat) -> [Row] {
        var rows = [Row()]
        for index in subviews.indices {
            let size = Self.size(of: subviews[index], width: width)
            let needed = rows[rows.count - 1].indices.isEmpty ? size.width : size.width + spacing
            if rows[rows.count - 1].width + needed > width, !rows[rows.count - 1].indices.isEmpty {
                rows.append(Row())
            }
            let added = rows[rows.count - 1].indices.isEmpty ? size.width : size.width + spacing
            rows[rows.count - 1].indices.append(index)
            rows[rows.count - 1].width += added
            rows[rows.count - 1].height = max(rows[rows.count - 1].height, size.height)
        }
        return rows.filter { !$0.indices.isEmpty }
    }
}
