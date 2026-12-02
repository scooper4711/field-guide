import Foundation
#if os(iOS)
import UIKit
#endif

/// Finishes work that must not stop halfway when the app goes to the background, such as closing a SQLite database in
/// the App Group: iOS suspends the app at once otherwise, and kills it for holding the file's lock (0xdead10cc). It
/// asks for time to finish and gives it back when the work is done, or when the time runs out.
@MainActor
struct BackgroundTime {
    /// Asks for the time; the closure it is given runs when the time runs out. Returns a token for `end`.
    let begin: (String, @escaping @MainActor () -> Void) -> Int
    let end: (Int) -> Void

    func finish(_ name: String, _ work: @escaping @MainActor () async -> Void) {
        let token = BackgroundTimeToken()
        token.value = begin(name) { [end] in token.end(with: end) }
        Task { @MainActor in
            await work()
            token.end(with: end)
        }
    }
}

/// The time asked for, given back once only.
@MainActor
private final class BackgroundTimeToken {
    var value: Int?

    func end(with end: (Int) -> Void) {
        guard let value else { return }
        self.value = nil
        end(value)
    }
}

extension BackgroundTime {
    /// The system's: background time on iOS; elsewhere the app keeps running, so there is none to ask for.
    static let system: BackgroundTime = {
        #if os(iOS)
        BackgroundTime(begin: { name, expired in
            UIApplication.shared.beginBackgroundTask(withName: name) { MainActor.assumeIsolated(expired) }.rawValue
        }, end: { UIApplication.shared.endBackgroundTask(UIBackgroundTaskIdentifier(rawValue: $0)) })
        #else
        BackgroundTime(begin: { _, _ in 0 }, end: { _ in })
        #endif
    }()
}
