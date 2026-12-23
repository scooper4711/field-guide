import Foundation

/// A place of the setting: a region, or a nation or other place in one.
public struct Place: Codable, Equatable, Hashable, Sendable, Identifiable {
    /// The place's name, which is also its bookmark's in the book that describes it.
    public var name: String
    /// The name of the region it is in; nil for a region.
    public var region: String?

    public init(name: String, region: String? = nil) {
        self.name = name
        self.region = region
    }

    /// `world.` and the name as a slug. The region isn't part of it: another book may put the place in another one.
    public var id: String {
        let folded = name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en"))
            .replacing(#/['’]/#, with: "")
        return "world." + folded.split { !$0.isLetter && !$0.isNumber }.joined(separator: "-")
    }

    public var isRegion: Bool { region == nil }
}

/// A box a book prints beside its prose ("Timeline", "Notable Figures"), its parts as sections: Notable Figures has an
/// introduction without a heading, then a section per figure.
public struct PlaceSidebar: Codable, Equatable, Sendable {
    public var heading: String
    /// The page it starts on, as the book numbers it.
    public var page: String
    public var sections: [DetailsSection]

    public init(heading: String, page: String, sections: [DetailsSection]) {
        self.heading = heading
        self.page = page
        self.sections = sections
    }
}

/// What a book says about a place: its prose, and for a region the sidebars printed on its and its places' pages.
public struct PlaceLore: Codable, Equatable, Sendable {
    /// The page its text starts on, as the book numbers it.
    public var page: String
    public var sections: [DetailsSection]
    public var sidebars: [PlaceSidebar]

    public init(page: String, sections: [DetailsSection] = [], sidebars: [PlaceSidebar] = []) {
        self.page = page
        self.sections = sections
        self.sidebars = sidebars
    }

    public var isEmpty: Bool { sections.isEmpty && sidebars.isEmpty }
}
