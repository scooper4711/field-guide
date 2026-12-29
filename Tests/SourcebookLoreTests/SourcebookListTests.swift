import Foundation
import Testing
@testable import SourcebookLore

@Suite struct SourcebookListTests {
    static let divineMysteries = Sourcebook(
        title: "Pathfinder Lost Omens Divine Mysteries", sku: "PZO13003E",
        aliases: ["Pathfinder Lost Omens- Divine Mysteries"], supplies: [.deityLore])
    static let list = SourcebookList(books: [divineMysteries], deities: [
        "abadar": LoreSources(stats: "Web Supplement", prose: "Pathfinder Lost Omens Divine Mysteries"),
        "anubis": LoreSources(stats: "Web Supplement")
    ])

    @Test func knowsABookByItsTitleFolderOrFileName() {
        for name in ["Pathfinder Lost Omens Divine Mysteries", "Pathfinder Lost Omens- Divine Mysteries",
                     "Pathfinder Lost Omens- Divine Mysteries PDF - Single File.pdf",
                     "PZO13003E Pathfinder Lost Omens: Divine Mysteries.pdf"] {
            #expect(Self.list.book(named: name) == Self.divineMysteries, "\(name)")
        }
        #expect(Self.list.book(named: "Pathfinder Lost Omens Gods & Magic") == nil)
    }

    @Test func findsTheFirstBookOfANameAlsoOnceTheListHasChanged() {
        var list = Self.list
        list.books.append(Sourcebook(title: "Other", aliases: ["Pathfinder Lost Omens- Divine Mysteries"],
                                     supplies: []))
        #expect(list.book(named: "Other.pdf")?.title == "Other" && list.title(of: "other") == "Other")
        #expect(list.book(named: "Pathfinder Lost Omens- Divine Mysteries") == Self.divineMysteries)
        list.books[1].aliases = ["Another"]
        #expect(list.title(of: "Another") == "Other" && list.title(of: "Unknown Book") == "Unknown Book")
    }

    @Test func listsTheDeitiesABookSupplies() {
        #expect(Set(Self.list.deities(from: Self.divineMysteries).keys) == ["abadar"])
    }

    @Test func namesEachSourceOnce() {
        #expect(LoreSources(stats: "A", prose: "A").books == ["A"])
        #expect(LoreSources(stats: "A", prose: "B").books == ["A", "B"])
        #expect(LoreSources().books.isEmpty)
    }

    @Test func shipsTheSurveyedList() throws {
        let list = SourcebookList.bundled
        let supplement = try #require(list.book(named: "Pathfinder Lost Omens Divine Mysteries Web Supplement"))
        #expect(supplement.downloadURL != nil && supplement.sku == "PZO13003WS")
        #expect(list.book(named: "PZO9303 Gods & Magic Web Supplement")?.isLegacy == true)
        #expect(list.deities.count > 400)
        #expect(list.deities.values.allSatisfy { sources in sources.books.allSatisfy { list.book(named: $0) != nil } })
    }

    @Test func shipsTheBestiariesInTheOrderTheyAreTried() {
        #expect(SourcebookList.bundled.bestiaries == [
            SharedBestiary(title: "Pathfinder Monster Core", isNewEdition: true),
            SharedBestiary(title: "Pathfinder Monster Core 2", isNewEdition: true),
            SharedBestiary(title: "Pathfinder Bestiary"), SharedBestiary(title: "Pathfinder Bestiary 2"),
            SharedBestiary(title: "Pathfinder Bestiary 3")
        ])
    }

    @Test func shipsASampleForEachGame() {
        let folder = "https://github.com/scooper4711/field-guide/raw/main/Resources/Review/"
        let supplies: [Sourcebook.Supply] = [.deityLore, .creatureLore, .detailsLore]
        #expect(SourcebookList.bundled.samples == [
            GameSample(game: "pf2e", book: Sourcebook(
                title: "Field Guide Sample Monster Core",
                downloadURL: URL(string: folder + "Field%20Guide%20Sample%20Monster%20Core.pdf"), supplies: supplies)),
            GameSample(game: "sf2e", book: Sourcebook(
                title: "Field Guide Sample Alien Core",
                downloadURL: URL(string: folder + "Field%20Guide%20Sample%20Alien%20Core.pdf"), supplies: supplies))
        ])
    }

    @Test func readsAFileNameWithoutItsDecorations() {
        #expect(Sourcebook.key("PZO13003E Pathfinder Lost Omens- Divine Mysteries PDF - Single File.pdf")
                == Sourcebook.key("Pathfinder Lost Omens Divine Mysteries"))
        #expect(Sourcebook.key("Divine Mysteries Single-File.PDF") == Sourcebook.key("Divine Mysteries"))
    }

    @Test func roundTripsThroughJSON() throws {
        let data = try JSONEncoder().encode(Self.list)
        #expect(try JSONDecoder().decode(SourcebookList.self, from: data) == Self.list)
    }
}
