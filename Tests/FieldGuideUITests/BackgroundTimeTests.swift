import Testing
@testable import FieldGuideUI

@Suite("Background time")
@MainActor
struct BackgroundTimeTests {
    @Test("Time is asked for before the work and given back once it is done")
    func finishes() async throws {
        var events: [String] = []
        let time = BackgroundTime(begin: { name, _ in events.append("begin \(name)"); return 7 },
                                  end: { events.append("end \($0)") })
        time.finish("Close") { events.append("work") }
        for _ in 0..<50 where events.count < 3 { try await Task.sleep(for: .milliseconds(10)) }
        #expect(events == ["begin Close", "work", "end 7"])
    }

    @Test("Time that runs out is given back at once, and not again when the work ends")
    func expires() async throws {
        var expire: (@MainActor () -> Void)?
        var ended: [Int] = []
        var release: CheckedContinuation<Void, Never>?
        let time = BackgroundTime(begin: { _, expired in expire = expired; return 3 }, end: { ended.append($0) })
        time.finish("Close") { await withCheckedContinuation { release = $0 } }
        for _ in 0..<50 where release == nil { try await Task.sleep(for: .milliseconds(10)) }
        expire?()
        #expect(ended == [3])
        release?.resume()
        try await Task.sleep(for: .milliseconds(50))
        #expect(ended == [3])
    }
}
