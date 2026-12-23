import CoreGraphics
import Foundation

/// Reads the sidebars in the margins of a region's pages: a heading, then text, which may go on in the next page's
/// margin, as a timeline does. A smaller heading opens a part, such as a figure in Notable Figures; first on its page,
/// it opens a sidebar. One without text under it is a picture's caption and is dropped, and so is a sidebar with a
/// stat block: it presents an item or feat, which the catalog has.
struct PlaceSidebarReader {
    private struct Sidebar {
        var heading: String
        /// The heading's last line, which a heading on two lines goes on from.
        var headingLine: TextLine
        let page: String
        var text = PlaceText()
        var hasRules = false
    }

    let style: PlaceStyle

    func sidebars(on pages: ArraySlice<PlacePage>) -> [PlaceSidebar] {
        var sidebars: [Sidebar] = []
        for index in pages.indices { read(pages[index], at: index, into: &sidebars) }
        return sidebars.filter { !$0.hasRules }.compactMap { sidebar in
            let sections = sidebar.text.sections { SidebarParagraphs(lines: $0).read() }
            guard !sections.isEmpty else { return nil }
            return PlaceSidebar(heading: sidebar.heading, page: sidebar.page, sections: sections)
        }
    }

    private func read(_ page: PlacePage, at index: Int, into sidebars: inout [Sidebar]) {
        var hasHeading = false
        for line in page.margin {
            guard let kind = style.kind(of: line) else { continue }
            if kind == .sidebar || kind == .section || kind == .part && !hasHeading {
                Self.open(line, on: page, continuing: hasHeading, in: &sidebars)
                hasHeading = true
            } else if let last = sidebars.indices.last, !sidebars[last].hasRules {
                switch kind {
                case .part: sidebars[last].text.open(DetailsSectionReader.headingText(line), at: line)
                case .rules: sidebars[last].hasRules = true
                case .text: sidebars[last].text.add(line, on: index)
                default: break
                }
            }
        }
    }

    /// Opens a sidebar, or adds the second line of the open one's heading.
    private static func open(_ line: TextLine, on page: PlacePage, continuing: Bool, in sidebars: inout [Sidebar]) {
        let heading = DetailsSectionReader.headingText(line)
        if continuing, let last = sidebars.last, last.text.isEmpty, line.continuesHeading(last.headingLine) {
            sidebars[sidebars.count - 1].heading += " " + heading
            sidebars[sidebars.count - 1].headingLine = line
        } else {
            sidebars.append(Sidebar(heading: heading, headingLine: line, page: page.label))
        }
    }
}
