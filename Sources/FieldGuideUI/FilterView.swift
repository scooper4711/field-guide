import FieldGuideKit
import PaintedSkins
import SwiftUI

/// How the filters show: in a popover from their button (the Mac), in a sheet in the middle of the screen sized to
/// them (the iPad, field-guide#152), or in a sheet they fill (an iPhone). Both sheets close with Done.
enum FilterPresentation {
    case popover, centeredSheet, fullSheet
}

/// Shows the filters from their button, as `FilterPresentation` says for the device.
struct FiltersPresentation: ViewModifier {
    @Binding var isPresented: Bool
    let showsOneColumn: Bool
    let store: CatalogStore
    /// The filters' height in the centered sheet, which its sizing follows.
    @State private var sheetHeight: CGFloat?

    func body(content: Content) -> some View {
        #if os(macOS)
        content.popover(isPresented: $isPresented) { filters(.popover) }
        #else
        if showsOneColumn {
            // An iPhone shows a popover as a sheet.
            content.popover(isPresented: $isPresented) { filters(.fullSheet) }
        } else {
            content.sheet(isPresented: $isPresented) {
                filters(.centeredSheet) { sheetHeight = $0 }
                    // A sheet that iOS keeps taller than the filters has its spare room under them.
                    .frame(maxHeight: .infinity, alignment: .top)
                    .presentationSizing(FiltersSizing(height: sheetHeight))
            }
        }
        #endif
    }

    private func filters(_ presentation: FilterPresentation,
                         heightChanged: @escaping (CGFloat) -> Void = { _ in }) -> some View {
        FilterView(presentation: presentation, heightChanged: heightChanged)
            .environment(store)
            .skinPopover { $0 }
    }
}

#if os(iOS)
/// The centered sheet's size: the filters' height once it is known, and again whenever it changes, as with a trait's
/// suggestions. The system's fitted sizing kept the height it asked for first, or grew.
private struct FiltersSizing: PresentationSizing {
    let height: CGFloat?

    func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize {
        ProposedViewSize(width: FilterView.width, height: height.map { min($0, FilterView.maximumHeight) })
    }
}
#endif

/// The level range and each facet's values, for narrowing the list, sized to what they hold.
struct FilterView: View {
    nonisolated static let width: CGFloat = 380
    nonisolated static let maximumHeight: CGFloat = 640
    @Environment(CatalogStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let presentation: FilterPresentation
    /// Told how high the filters are, at first and whenever that changes.
    var heightChanged: (CGFloat) -> Void = { _ in }

    @State private var contentHeight: CGFloat?

    var body: some View {
        // One scroll view, sized to the filters up to the limit. Switching to a scroll view only when they didn't fit
        // made a new field when the keyboard shrank the popover, and the field lost the keyboard.
        ScrollViewReader { scroller in
            ScrollView {
                content(scroller).onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                    contentHeight = $0
                    heightChanged($0)
                }
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: fillsSheet ? nil : Self.width)
        .modifier(PopoverHeight(height: fillsSheet ? nil : fittedHeight))
    }

    private var fillsSheet: Bool {
        presentation == .fullSheet
    }

    private var fittedHeight: CGFloat {
        min(contentHeight ?? Self.maximumHeight, Self.maximumHeight)
    }

    private func content(_ scroller: ScrollViewProxy) -> some View {
        @Bindable var store = store
        return VStack(alignment: .leading, spacing: 18) {
            if let range = store.levelRange {
                LevelRange(range: range, minimum: $store.query.minimumLevel, maximum: $store.query.maximumLevel)
            }
            ForEach(FacetControl.ordered(store.facets, options: store.options)) { facet in
                // The keyboard would cover the suggestions of a field low in the filters.
                FacetFilter(facet: facet) { withAnimation { scroller.scrollTo(facet) } }
                    .id(facet)
            }
            HStack {
                Spacer()
                Button("Clear Filters") {
                    store.query = EntryQuery(text: store.query.text, searchesText: store.query.searchesText)
                }
                .disabled(!store.query.isFiltered)
                .skinButton(.plain) { $0.buttonStyle(.bordered) }
                // The count bar has a Clear Filters too.
                .accessibilityIdentifier("FilterView.clear")
                if presentation != .popover {
                    Button("Done") { dismiss() }
                        .skinButton(.primary) { $0.buttonStyle(.borderedProminent) }
                        .accessibilityIdentifier("FilterView.done")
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
        let lower = minimum ?? range.lowerBound
        let upper = maximum ?? range.upperBound
        HStack {
            Text("Level").font(.headline)
            Spacer()
            LevelMenu(title: "Lowest Level", value: lower, levels: range,
                      allowed: LevelBounds.lowerChoices(in: range, upper: upper)) {
                set($minimum, $0, unset: range.lowerBound)
            }
            Text("–")
            LevelMenu(title: "Highest Level", value: upper, levels: range,
                      allowed: LevelBounds.upperChoices(in: range, lower: lower)) {
                set($maximum, $0, unset: range.upperBound)
            }
        }
    }

    /// Sets a bound, clearing it when set to the end of the range, where it doesn't narrow the list.
    private func set(_ bound: Binding<Int?>, _ value: Int, unset: Int) {
        bound.wrappedValue = value == unset ? nil : value
    }
}

/// The levels each end of the range may take, so that the lower can't pass the upper: both may be the same level.
/// The other end may lie outside the range, as after switching to a system whose levels end sooner: it counts as
/// the range's nearest end.
enum LevelBounds {
    static func lowerChoices(in range: ClosedRange<Int>, upper: Int) -> ClosedRange<Int> {
        range.lowerBound...range.clamped(upper)
    }

    static func upperChoices(in range: ClosedRange<Int>, lower: Int) -> ClosedRange<Int> {
        range.clamped(lower)...range.upperBound
    }
}

extension ClosedRange<Int> {
    /// The value, or the end of the range nearest to it.
    func clamped(_ value: Int) -> Int {
        Swift.min(Swift.max(value, lowerBound), upperBound)
    }
}

/// One end of the level range, as a menu of every level; those it can't take are grayed out.
private struct LevelMenu: View {
    let title: String
    let value: Int
    let levels: ClosedRange<Int>
    let allowed: ClosedRange<Int>
    let choose: (Int) -> Void

    var body: some View {
        Menu {
            ForEach(Array(levels), id: \.self) { level in
                Button { choose(level) } label: {
                    if level == value { Label("\(level)", systemImage: "checkmark") } else { Text("\(level)") }
                }
                .disabled(!allowed.contains(level))
            }
        } label: {
            FilterMenuLabel(text: "\(value)").monospacedDigit()
        }
        .filterMenuStyle()
        .fixedSize()
        .accessibilityLabel(title)
        .accessibilityValue("\(value)")
    }
}

/// One facet: its title, the control that suits how many values it has, and All or Any where that applies.
struct FacetFilter: View {
    @Environment(CatalogStore.self) private var store
    let facet: Facet
    /// Called when typing makes the facet higher.
    var grewWhileTyping: () -> Void = {}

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
                    FacetTokenField(facet: facet, values: values, grewWhileTyping: grewWhileTyping)
                }
            }
            if facet.offersAllOrAny {
                AllOrAny(facet: facet)
            }
        }
    }
}

/// Which control a facet gets, by how many values it has.
enum FacetControl: Equatable {
    case pills, menu, tokenField

    static let pillLimit = 5
    static let menuLimit = 16

    /// The facets that have values, those with a token field last, each group in its own order.
    static func ordered(_ facets: [Facet], options: FacetOptions) -> [Facet] {
        let shown = facets.filter { !options.values(of: $0).isEmpty }
        let isField = { (facet: Facet) in kind(valueCount: options.values(of: facet).count) == .tokenField }
        return shown.filter { !isField($0) } + shown.filter(isField)
    }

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
