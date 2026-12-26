import AppNotices
import Testing
@testable import FieldGuideUI

@Suite struct AboutTests {
    /// Apple asks for the policy inside the app. About shows the link on iPhone and iPad, and the Mac's Help menu
    /// takes it from here too.
    @Test func aboutLinksToThePrivacyPolicy() {
        #expect(AboutInfo.fieldGuide.privacyURL == AboutInfo.fieldGuidePrivacyURL)
        #expect(AboutInfo.fieldGuidePrivacyURL.absoluteString
            == "https://github.com/scooper4711/field-guide/blob/main/PRIVACY.md")
    }
}
