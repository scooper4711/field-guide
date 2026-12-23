import SourcebookLore
import SwiftUI

/// A sourcebook, what it supplies, and whether Field Guide has read it. One not read yet can be downloaded through
/// Scrollkeeper when the user owns it there, or from Paizo when it's free; there is no link to buy one.
struct SourcebookRowView: View {
    let row: SourcebookRow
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
            if row.isRead {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                    .accessibilityLabel("Processed")
            } else if let sku = row.book.sku, scrollkeeper.owns(sku: sku) {
                if scrollkeeper.downloadsOnRequest {
                    Button("Download") { scrollkeeper.open(sku: sku) }.formRowButtonStyle()
                } else {
                    Text(scrollkeeper.owned[sku] == true ? "Use Import from Scrollkeeper… to process it"
                                                         : "Download it in Scrollkeeper")
                        .font(.caption).foregroundStyle(.secondary)
                }
            } else if let url = row.book.downloadURL {
                Link("Get", destination: url).formRowButtonStyle()
            } else if scrollkeeper.lacks(sku: row.book.sku) {
                Text("Not in your library").font(.caption).foregroundStyle(.secondary)
            } else {
                // Without Scrollkeeper's list, or a SKU to look the book up by, whether the user owns it is unknown.
                Text("Use Add PDFs… to process it").font(.caption).foregroundStyle(.secondary)
            }
        }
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
