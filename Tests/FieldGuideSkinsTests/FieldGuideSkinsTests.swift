import FieldGuideSkins
import Foundation
import PaintedSkins
import Testing

@Suite struct FieldGuideSkinsTests {
    @Test func theSkinsReadBackAsTheyWereWritten() throws {
        let data = try FieldGuideSkinTables.catalog.encodedData()
        let read = try SkinCatalog(data: data)
        #expect(try read.encodedData() == data)
    }

    @Test func theFileHoldsStarshipsHeadingAndTheLevels() throws {
        let file = try #require(try JSONSerialization.jsonObject(with: FieldGuideSkinTables.catalog.encodedData())
            as? [String: Any])
        let skins = try #require(file["skins"] as? [String: [String: [String: Any]]])
        #expect(file["format"] as? Int == SkinData.format)
        #expect(skins["starship"]?["faces"]?["fieldGuideHeading"] != nil)
        #expect(skins["parchment"]?["faces"]?["fieldGuideHeading"] == nil)
        #expect(skins.keys.sorted() == ["parchment", "starship"])
    }
}
