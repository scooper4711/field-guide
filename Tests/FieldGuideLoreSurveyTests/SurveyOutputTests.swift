import Foundation
import SourcebookLore
import Testing
@testable import FieldGuideLoreSurvey

@Suite struct SurveyOutputTests {
    /// Two games and three bestiaries, in an order no sorting gives.
    static let shipped = SourcebookList(
        books: [Sourcebook(title: "An Old Book", supplies: [.deityLore])],
        bestiaries: [SharedBestiary(title: "Remaster", isNewEdition: true), SharedBestiary(title: "Third"),
                     SharedBestiary(title: "First")],
        samples: [GameSample(game: "sf2e", book: Sourcebook(title: "Star Sample", supplies: [.deityLore])),
                  GameSample(game: "pf2e", book: Sourcebook(title: "Path Sample", supplies: [.creatureLore]))])

    @Test("A new survey keeps the bestiaries and samples, which it doesn't find itself")
    func keepsWhatIsWrittenByHand() throws {
        let output = SurveyOutput(deities: [], books: [], findings: [:], shipped: Self.shipped)
        let merged = LoreBooks.merge(into: output.list, titles: ["First"], supply: .creatureLore,
                                     catalog: LoreBooks.Catalog(products: [], games: [:]))
        let written = try JSONDecoder().decode(SourcebookList.self, from: SurveyOutput.encoder.encode(merged))
        #expect(written.bestiaries == Self.shipped.bestiaries)
        #expect(written.samples == Self.shipped.samples)
        #expect(written.books.map(\.title) == ["First"])
    }

    @Test("The shipped list is written as the survey writes it")
    func writesTheShippedListUnchanged() throws {
        let file = URL(filePath: #filePath).deletingLastPathComponent()
            .appending(path: "../../Sources/SourcebookLore/Resources/sourcebooks.json").standardizedFileURL
        let data = try Data(contentsOf: file)
        let list = try JSONDecoder().decode(SourcebookList.self, from: data)
        #expect(try SurveyOutput.encoder.encode(list) == data)
    }
}
