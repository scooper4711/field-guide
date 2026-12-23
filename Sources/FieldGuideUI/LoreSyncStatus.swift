import Foundation

/// Whether lore syncs with the user's other devices, for the Sourcebooks screen.
public enum LoreSyncStatus: Equatable, Sendable {
    /// This build can't use iCloud, so nothing is said.
    case unsupported
    /// iCloud is off or signed out: lore stays on this device.
    case off
    case on

    /// The Info.plist key naming the iCloud container, which builds with the iCloud entitlements write.
    public static let containerKey = "LoreSyncContainer"

    /// The container this build names, or empty.
    public static var bundleContainer: String {
        Bundle.main.object(forInfoDictionaryKey: containerKey) as? String ?? ""
    }

    /// The Sourcebooks screen's line about syncing, or nil for none.
    public var text: String? {
        switch self {
        case .unsupported: nil
        case .off: "iCloud is off: lore stays on this device."
        case .on: "Lore syncs through your iCloud, so books read on your other devices show here too."
        }
    }
}
