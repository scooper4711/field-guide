import FieldGuideKit
import SwiftUI

/// A facet with many values: the chosen ones as chips with an ✕, and a field that suggests values containing what is
/// typed. Return picks the first suggestion.
struct FacetTokenField: View {
    static let suggestionLimit = 6
    @Environment(CatalogStore.self) private var store
    let facet: Facet
    let values: [String]
    /// Called when more suggestions show, or a chip starts a new row, while the field has the keyboard.
    let grewWhileTyping: () -> Void
    @State private var typed: String
    @FocusState private var isTyping: Bool

    /// `typed` starts the field with text in it, for tests.
    init(facet: Facet, values: [String], typed: String = "", grewWhileTyping: @escaping () -> Void = {}) {
        self.facet = facet
        self.values = values
        self.grewWhileTyping = grewWhileTyping
        _typed = State(initialValue: typed)
    }

    var body: some View {
        let chosen = store.query.chosen[facet] ?? []
        let suggested = Self.suggestions(for: typed, among: values, leaving: chosen)
        VStack(alignment: .leading, spacing: 4) {
            FlowLayout(spacing: 6) {
                ForEach(values.filter(chosen.contains), id: \.self) { value in
                    Chip(value: value) { store.toggle(value, of: facet) }
                }
                TextField("Type a \(facet.singular)", text: $typed)
                    .textFieldStyle(.plain)
                    .focused($isTyping)
                    .frame(minWidth: 140)
                    .onSubmit { if let first = suggested.first { choose(first) } }
                    .accessibilityLabel("\(facet.title) Field")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(8)
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.secondary.opacity(0.5)))
            ForEach(suggested, id: \.self) { value in
                Button { choose(value) } label: {
                    Text(value).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { old, new in
            if isTyping, new > old { grewWhileTyping() }
        }
    }

    private func choose(_ value: String) {
        store.toggle(value, of: facet)
        typed = ""
        isTyping = true
    }

    /// The values not chosen yet that contain `typed`, those starting with it first; none before anything is typed.
    static func suggestions(for typed: String, among values: [String], leaving chosen: Set<String>) -> [String] {
        let text = typed.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return [] }
        let matching = values.filter { !chosen.contains($0) && $0.localizedCaseInsensitiveContains(text) }
        let starting = matching.filter { $0.range(of: text, options: [.caseInsensitive, .anchored]) != nil }
        return Array((starting + matching.filter { !starting.contains($0) }).prefix(suggestionLimit))
    }
}

/// A chosen value with an ✕ that unchooses it.
private struct Chip: View {
    let value: String
    let remove: () -> Void

    var body: some View {
        Button(action: remove) {
            HStack(spacing: 4) {
                Text(value.uppercased()).font(.caption.bold())
                    .lineLimit(1)
                    .truncationMode(.middle)
                Image(systemName: "xmark").font(.caption2.bold())
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .foregroundStyle(.white)
            .background(Color(red: 0.36, green: 0.05, blue: 0.05), in: RoundedRectangle(cornerRadius: 4))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Remove \(value)")
    }
}

extension Facet {
    /// The facet's name for one of its values, as in "Type a trait".
    var singular: String {
        switch self {
        case .traits: "trait"
        case .source: "source"
        default: title.lowercased()
        }
    }
}
