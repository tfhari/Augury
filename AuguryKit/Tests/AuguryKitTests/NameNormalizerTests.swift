import XCTest
@testable import AuguryKit

final class NameNormalizerTests: XCTestCase {

    func testCaseAndLeadingThe() {
        XCTAssertTrue(NameNormalizer.matches("The Eye of Wrath", "Eye of Wrath"))
        XCTAssertTrue(NameNormalizer.matches("Shuriken Pistol", "Shuriken pistol"))
        XCTAssertTrue(NameNormalizer.matches("The Spear of Twilight", "Spear of Twilight"))
    }

    func testAccentsAndPunctuation() {
        XCTAssertEqual(NameNormalizer.key("Faolchú"), "faolchu")
        XCTAssertEqual(NameNormalizer.key("T'au Empire"), "t au empire")
        XCTAssertEqual(NameNormalizer.key("Kombi-rokkit - Busta Rokkit"), "kombi rokkit busta rokkit")
    }

    func testKnownAliases() {
        XCTAssertTrue(NameNormalizer.matches("Channeler stones", "Channeller Stones"))
        XCTAssertTrue(NameNormalizer.matches("Corsair blaster", "Blaster"))
    }

    func testTheAloneIsKept() {
        XCTAssertEqual(NameNormalizer.key("The"), "the")
    }
}
