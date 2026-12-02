import FieldGuideKit
import SwiftUI

/// The level range and each facet's values, for narrowing the list, in a popover sized to what they hold.
struct FilterView: View {
    static let width: CGFloat = 380
    static let maximumHeight: CGFloat = 640
    @Environment(CatalogStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    /// True where the filters fill a sheet, as on an iPhone, which then needs a way to close it.
    let isSheet: Bool

    @State private var contentHeight: CGFloat?

    var body: some View {
        // One scroll view, sized to the filters up to the limit. Switching to a scroll view only when they didn't fit
        // made a new field when the keyboard shrank the popover, and the field lost the keyboard.
        ScrollView {
            content.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: isSheet ? nil : Self.width)
        .modifier(PopoverHeight(height: isSheet ? nil : fittedHeight))
    }

    private var fittedHeight: CGFloat {
        min(contentHeight ?? Self.maximumHeight, Self.maximumHeight)
    }

    private var content: some View {
        @Bindable var store = store
        return VStack(alignment: .leading, spacing: 18) {
            if let range = store.levelRange {
                LevelRange(range: range, minimum: $store.query.minimumLevel, maximum: $store.query.maximumLevel)
            }
            ForEach(store.facets.filter { !store.options.values(of: $0).isEmpty }) { facet in
                FacetFilter(facet: facet)
            }
            HStack {
                Spacer()
                Button("Clear Filters") {
                    store.query = EntryQuery(text: store.query.text, searchesText: store.query.searchesText)
                }
                .disabled(!store.query.isFiltered)
                // The count bar has a Clear Filters too.
                .accessibilityIdentifier("FilterView.clear")
                if isSheet {
                    Button("Done") { dismiss() }
                        .bold()
                }
            }
        }
        .padding(20)
    }
}

/// The popover's height, following the filters as suggestions or chips change it. The Mac's popover keeps its size
/// while the frame allows it, so there the height is exact. iOS may give less, as when the keyboard is up, and then
/// the filters scroll.
private struct PopoverHeight: ViewModifier {
    let height: CGFloat?

    func body(content: Content) -> some View {
        #if os(macOS)
        content.frame(height: height)
        #else
        content.frame(idealHeight: height, maxHeight: height)
        #endif
    }
}

/// The lowest and highest level to list.
struct LevelRange: View {
    let range: ClosedRange<Int>
    @Binding var minimum: Int?
    @Binding var maximum: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Level").font(.headline)
            Stepper("From \(minimum ?? range.lowerBound)", value: bound($minimum, default: range.lowerBound),
                    in: range)
            Stepper("To \(maximum ?? range.upperBound)", value: bound($maximum, default: range.upperBound),
                    in: range)
        }
    }

    /// A binding that reads the default when no bound is set and clears the bound when set back to it.
    private func bound(_ value: Binding<Int?>, default fallback: Int) -> Binding<Int> {
        Binding(get: { value.wrappedValue ?? fallback },
                set: { value.wrappedValue = $0 == fallback ? nil : $0 })
    }
}

/// One facet: its title, the control that suits how many values it has, and All or Any where that applies.
struct FacetFilter: View {
    @Environment(CatalogStore.self) private var store
    let facet: Facet

    var body: some View {
        let values = store.options.values(of: facet)
        let kind = FacetControl.kind(valueCount: values.count)
        VStack(alignment: .leading, spacing: 6) {
            if kind == .menu {
                HStack {
                    // The title keeps its room; a long choice in the menu is cut short instead.
                    Text(facet.title).font(.headline).layoutPriority(1)
                    Spacer()
                    FacetMenu(facet: facet, values: values)
                }
            } else {
                Text(facet.title).font(.headline)
                if kind == .pills {
                    FacetPills(facet: facet, values: values)
                } else {
                    FacetTokenField(facet: facet, values: values)
                }
            }
            if facet.holdsSeveral {
                AllOrAny(facet: facet)
            }
        }
    }
}

/// Which control a facet gets, by how many values it has.
enum FacetControl: Equatable {
    case pills, menu, tokenField

    static let pillLimit = 5
    static let menuLimit = 12

    static func kind(valueCount: Int) -> FacetControl {
        if valueCount <= pillLimit { return .pills }
        return valueCount <= menuLimit ? .menu : .tokenField
    }
}

/// Whether an entry must have all the chosen values or any of them.
private struct AllOrAny: View {
    @Environment(CatalogStore.self) private var store
    let facet: Facet

    var body: some View {
        @Bindable var store = store
        Picker(facet.title, selection: Binding(get: { store.query.requiresAll(facet) },
                                                set: { store.query.requiresAll[facet] = $0 })) {
            Text("All of These").tag(true)
            Text("Any of These").tag(false)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
    }
}
