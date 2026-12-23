import SourcebookLore
import SwiftUI

/// A sourcebook, what it supplies, and whether Field Guide has read it. One not read yet can be downloaded through
/// Scrollkeeper when the user owns it there, or from Paizo when it's free; there is no link to buy one.
struct SourcebookRowView: View {
    let row: SourcebookRow
    /// Reads what Scrollkeeper has downloaded.
    let process: () -> Void
    @Environment(ScrollkeeperLink.self) private var scrollkeeper

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(row.book.title)
                Text(row.supplies)
                    .font(.caption).foregroundStyle(.secondary)
                if row.isReadElsewhere {
                    Text("Processed on another device").font(.caption).foregroundStyle(.secondary)
                }
                if row.needsItsPDF {
                    Text("Couldn't reach its PDF to read it again. Use Add PDFs… for better lore.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            nextStep
        }
    }

    @ViewBuilder private var nextStep: some View {
        switch scrollkeeper.step(for: row) {
        case .processed:
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).accessibilityLabel("Processed")
        case .download(let sku):
            Button("Download") { scrollkeeper.download(sku: sku) }.formRowButtonStyle()
        case .process:
            Button("Process", action: process).formRowButtonStyle()
        case .get(let url):
            Link("Get", destination: url).formRowButtonStyle()
        case .downloadInScrollkeeper: note("Download it in Scrollkeeper")
        case .notOwned: note("Not in your library")
        case .addPDFs: note("Use Add PDFs… to process it")
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.caption).foregroundStyle(.secondary)
    }
}

extension View {
    /// Text buttons in a Form row.
    @ViewBuilder
    func formRowButtonStyle() -> some View {
        #if os(macOS)
        // Push buttons, as in System Settings: borderless ones draw gray on the Mac and look disabled.
        buttonStyle(.bordered)
        #else
        // In a Form row a tap would trigger every button; borderless buttons each take only their own taps.
        buttonStyle(.borderless)
        #endif
    }
}
