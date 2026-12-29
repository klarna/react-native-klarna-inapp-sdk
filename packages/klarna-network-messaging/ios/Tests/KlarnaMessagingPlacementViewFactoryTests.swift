import XCTest
import KlarnaCore
import KlarnaNetworkMessaging
@testable import react_native_klarna_network_messaging

private let autoSize = PlacementType.autoSize.rawValue
private let badge = PlacementType.badge.rawValue
private typealias Factory = KlarnaMessagingPlacementViewFactory

class KlarnaMessagingPlacementViewFactoryTests: XCTestCase {

    // MARK: - parseTheme

    func testParseTheme_lightMapsToLight() {
        XCTAssertEqual(KlarnaMessagingPlacementViewFactory.parseTheme("light"), .light)
    }

    func testParseTheme_darkMapsToDark() {
        XCTAssertEqual(KlarnaMessagingPlacementViewFactory.parseTheme("dark"), .dark)
    }

    func testParseTheme_automaticMapsToAutomatic() {
        XCTAssertEqual(KlarnaMessagingPlacementViewFactory.parseTheme("automatic"), .automatic)
    }

    func testParseTheme_unknownReturnsNil() {
        XCTAssertNil(KlarnaMessagingPlacementViewFactory.parseTheme("neon"))
    }

    func testParseTheme_emptyReturnsNil() {
        XCTAssertNil(KlarnaMessagingPlacementViewFactory.parseTheme(""))
    }

    func testParseTheme_isCaseSensitive() {
        XCTAssertNil(KlarnaMessagingPlacementViewFactory.parseTheme("LIGHT"))
        XCTAssertNil(KlarnaMessagingPlacementViewFactory.parseTheme("Dark"))
    }

    // MARK: - parseTextAlignment

    func testParseTextAlignment_startMapsToLeading() {
        XCTAssertEqual(Factory.parseTextAlignment("start"), .leading)
    }

    func testParseTextAlignment_centerMapsToCenter() {
        XCTAssertEqual(Factory.parseTextAlignment("center"), .center)
    }

    func testParseTextAlignment_endMapsToTrailing() {
        XCTAssertEqual(Factory.parseTextAlignment("end"), .trailing)
    }

    func testParseTextAlignment_emptyReturnsNil() {
        // JS sends "" when the field is not set.
        XCTAssertNil(Factory.parseTextAlignment(""))
    }

    func testParseTextAlignment_unknownReturnsNil() {
        XCTAssertNil(Factory.parseTextAlignment("justify"))
        XCTAssertNil(Factory.parseTextAlignment("leading"))
    }

    func testParseTextAlignment_isCaseSensitive() {
        XCTAssertNil(Factory.parseTextAlignment("START"))
        XCTAssertNil(Factory.parseTextAlignment("Center"))
    }

    // MARK: - parseBadgeAlignment

    func testParseBadgeAlignment_startMapsToLeading() {
        XCTAssertEqual(Factory.parseBadgeAlignment("start"), .leading)
    }

    func testParseBadgeAlignment_endMapsToTrailing() {
        XCTAssertEqual(Factory.parseBadgeAlignment("end"), .trailing)
    }

    func testParseBadgeAlignment_startOfTextMapsToLeadingOfText() {
        XCTAssertEqual(Factory.parseBadgeAlignment("startOfText"), .leadingOfText)
    }

    func testParseBadgeAlignment_emptyReturnsNil() {
        XCTAssertNil(Factory.parseBadgeAlignment(""))
    }

    func testParseBadgeAlignment_unknownReturnsNil() {
        // A text alignment value is not a badge alignment.
        XCTAssertNil(Factory.parseBadgeAlignment("center"))
        XCTAssertNil(Factory.parseBadgeAlignment("leadingOfText"))
    }

    func testParseBadgeAlignment_isCaseSensitive() {
        XCTAssertNil(Factory.parseBadgeAlignment("StartOfText"))
        XCTAssertNil(Factory.parseBadgeAlignment("startoftext"))
    }

    // MARK: - usesScaledFont

    func testUsesScaledFont_familyOrValidSizeIsTrue() {
        XCTAssertTrue(Factory.usesScaledFont(fontFamily: "Pacifico", fontSize: 0))
        XCTAssertTrue(Factory.usesScaledFont(fontFamily: "", fontSize: 12))
        XCTAssertTrue(Factory.usesScaledFont(fontFamily: "", fontSize: 0.5))
    }

    func testUsesScaledFont_neitherIsFalse() {
        XCTAssertFalse(Factory.usesScaledFont(fontFamily: "", fontSize: 0))
    }

    func testUsesScaledFont_invalidSizesAreFalse() {
        for size in [CGFloat(-1), .nan, .infinity, -.infinity] {
            XCTAssertFalse(Factory.usesScaledFont(fontFamily: "", fontSize: size), "fontSize \(size)")
        }
    }

    // MARK: - makeFont

    private let noFont: (String, CGFloat) -> UIFont? = { _, _ in
        XCTFail("loadFont must not be called")
        return nil
    }

    private func scaled(_ font: UIFont) -> UIFont {
        UIFontMetrics.default.scaledFont(for: font)
    }

    func testMakeFont_nothingSetReturnsNil() {
        XCTAssertNil(Factory.makeFont(fontFamily: "", fontSize: 0, loadFont: noFont))
    }

    func testMakeFont_invalidSizeAloneReturnsNil() {
        for size in [CGFloat(-1), .nan, .infinity] {
            XCTAssertNil(Factory.makeFont(fontFamily: "", fontSize: size, loadFont: noFont), "fontSize \(size)")
        }
    }

    func testMakeFont_sizeOnlyGivesTheSystemFontAtThatSize() {
        let font = Factory.makeFont(fontFamily: "", fontSize: 18, loadFont: noFont)
        XCTAssertEqual(font, scaled(.systemFont(ofSize: 18)))
    }

    func testMakeFont_familyWithoutSizeLoadsItAt14() {
        let brand = UIFont(name: "Courier", size: 14)!
        var requested: (String, CGFloat)?
        let font = Factory.makeFont(fontFamily: "Courier", fontSize: 0) { family, size in
            requested = (family, size)
            return brand
        }
        XCTAssertEqual(requested?.0, "Courier")
        XCTAssertEqual(requested?.1, 14)
        XCTAssertEqual(font, scaled(brand))
    }

    func testMakeFont_familyAndSizeLoadsItAtThatSize() {
        var requestedSize: CGFloat?
        let font = Factory.makeFont(fontFamily: "Courier", fontSize: 20) { family, size in
            requestedSize = size
            return UIFont(name: family, size: size)
        }
        XCTAssertEqual(requestedSize, 20)
        XCTAssertEqual(font, scaled(UIFont(name: "Courier", size: 20)!))
    }

    func testMakeFont_familyWithInvalidSizeLoadsItAt14() {
        var requestedSize: CGFloat?
        _ = Factory.makeFont(fontFamily: "Courier", fontSize: .nan) { _, size in
            requestedSize = size
            return nil
        }
        XCTAssertEqual(requestedSize, 14)
    }

    func testMakeFont_fontThatCannotBeLoadedFallsBackToTheSystemFont() {
        let font = Factory.makeFont(fontFamily: "Missing", fontSize: 16) { _, _ in nil }
        XCTAssertEqual(font, scaled(.systemFont(ofSize: 16)))
    }

    func testMakeFont_followsTheSystemTextSize() {
        let large = UITraitCollection(preferredContentSizeCategory: .accessibilityExtraExtraExtraLarge)
        let font = Factory.makeFont(fontFamily: "", fontSize: 14, traitCollection: large, loadFont: noFont)
        XCTAssertEqual(
            font?.pointSize,
            UIFontMetrics.default.scaledFont(for: .systemFont(ofSize: 14), compatibleWith: large).pointSize
        )
        XCTAssertGreaterThan(font?.pointSize ?? 0, 14)
    }

    // MARK: - makeStyle

    private func makeStyle(
        textAlignment: String = "",
        badgeAlignment: String = "",
        fontFamily: String = "",
        fontSize: CGFloat = 0,
        textColor: UIColor? = nil,
        loadFont: ((String, CGFloat) -> UIFont?)? = nil
    ) -> KlarnaMessagingPlacementStyle? {
        Factory.makeStyle(
            textAlignment: textAlignment,
            badgeAlignment: badgeAlignment,
            fontFamily: fontFamily,
            fontSize: fontSize,
            textColor: textColor,
            loadFont: loadFont ?? noFont
        )
    }

    func testMakeStyle_nothingSetReturnsNil() {
        XCTAssertNil(makeStyle())
    }

    func testMakeStyle_onlyUnknownAlignmentsReturnsNil() {
        XCTAssertNil(makeStyle(textAlignment: "justify", badgeAlignment: "middle"))
    }

    func testMakeStyle_allFieldsSet() {
        let courier = UIFont(name: "Courier", size: 18)!
        let style = makeStyle(
            textAlignment: "center",
            badgeAlignment: "startOfText",
            fontFamily: "Courier",
            fontSize: 18,
            textColor: .red,
            loadFont: { _, _ in courier }
        )
        XCTAssertEqual(
            style,
            KlarnaMessagingPlacementStyle(
                textAlignment: .center,
                badgeAlignment: .leadingOfText,
                font: scaled(courier),
                textColor: .red
            )
        )
    }

    func testMakeStyle_onlyTextAlignment() {
        XCTAssertEqual(makeStyle(textAlignment: "end"), KlarnaMessagingPlacementStyle(textAlignment: .trailing))
    }

    func testMakeStyle_onlyBadgeAlignment() {
        XCTAssertEqual(makeStyle(badgeAlignment: "end"), KlarnaMessagingPlacementStyle(badgeAlignment: .trailing))
    }

    func testMakeStyle_onlyFontSize() {
        XCTAssertEqual(
            makeStyle(fontSize: 12),
            KlarnaMessagingPlacementStyle(font: scaled(.systemFont(ofSize: 12)))
        )
    }

    func testMakeStyle_onlyFontFamily() {
        let courier = UIFont(name: "Courier", size: 14)!
        XCTAssertEqual(
            makeStyle(fontFamily: "Courier", loadFont: { _, _ in courier }),
            KlarnaMessagingPlacementStyle(font: scaled(courier))
        )
    }

    func testMakeStyle_onlyTextColor() {
        XCTAssertEqual(makeStyle(textColor: .clear), KlarnaMessagingPlacementStyle(textColor: .clear))
    }

    // MARK: - makeConfiguration

    func testMakeConfiguration_badgeReturnsBadgeVariant() {
        let config = KlarnaMessagingPlacementViewFactory.makeConfiguration(
            placementType: badge,
            theme: .light,
            amount: 1000,
            currency: "USD"
        )
        XCTAssertEqual(config, .creditPromotionBadge(amount: 1000, currency: "USD", theme: .light))
    }

    func testMakeConfiguration_autoSizeReturnsAutoSizeVariant() {
        let config = KlarnaMessagingPlacementViewFactory.makeConfiguration(
            placementType: autoSize,
            theme: .dark,
            amount: 2000,
            currency: "EUR"
        )
        XCTAssertEqual(config, .creditPromotionAutoSize(amount: 2000, currency: "EUR", theme: .dark))
    }

    func testMakeConfiguration_unknownDefaultsToAutoSize() {
        let config = KlarnaMessagingPlacementViewFactory.makeConfiguration(
            placementType: "SomethingElse",
            theme: .automatic,
            amount: 500,
            currency: "SEK"
        )
        XCTAssertEqual(config, .creditPromotionAutoSize(amount: 500, currency: "SEK", theme: .automatic))
    }

    func testMakeConfiguration_emptyDefaultsToAutoSize() {
        let config = KlarnaMessagingPlacementViewFactory.makeConfiguration(
            placementType: "",
            theme: .automatic,
            amount: 0,
            currency: "GBP"
        )
        XCTAssertEqual(config, .creditPromotionAutoSize(amount: 0, currency: "GBP", theme: .automatic))
    }

    func testMakeConfiguration_nilThemeFlowsThroughToConfiguration() {
        // When theme is nil the factory must not synthesize a default; the
        // configuration must carry nil so the native SDK applies its own.
        let autoSizeConfig = KlarnaMessagingPlacementViewFactory.makeConfiguration(
            placementType: autoSize,
            theme: nil,
            amount: 1000,
            currency: "USD"
        )
        XCTAssertEqual(autoSizeConfig, .creditPromotionAutoSize(amount: 1000, currency: "USD", theme: nil))

        let badgeConfig = KlarnaMessagingPlacementViewFactory.makeConfiguration(
            placementType: badge,
            theme: nil,
            amount: 1000,
            currency: "USD"
        )
        XCTAssertEqual(badgeConfig, .creditPromotionBadge(amount: 1000, currency: "USD", theme: nil))
    }

    func testMakeConfiguration_explicitThemeFlowsThroughToConfiguration() {
        let config = KlarnaMessagingPlacementViewFactory.makeConfiguration(
            placementType: autoSize,
            theme: .dark,
            amount: 1000,
            currency: "USD"
        )
        XCTAssertEqual(config, .creditPromotionAutoSize(amount: 1000, currency: "USD", theme: .dark))
    }

    func testMakeConfiguration_largeAmountIsNotTruncated() {
        // Amounts arrive from JS as Int64; values above Int32.max must survive the Int conversion.
        let config = KlarnaMessagingPlacementViewFactory.makeConfiguration(
            placementType: autoSize,
            theme: nil,
            amount: 9_999_999_999,
            currency: "JPY"
        )
        XCTAssertEqual(config, .creditPromotionAutoSize(amount: 9_999_999_999, currency: "JPY", theme: nil))
    }

    func testMakeConfiguration_caseSensitiveOnBadge() {
        // Only exact "CreditPromotionBadge" returns the badge variant.
        let config = KlarnaMessagingPlacementViewFactory.makeConfiguration(
            placementType: "creditpromotionbadge",
            theme: .automatic,
            amount: 100,
            currency: "NOK"
        )
        XCTAssertEqual(config, .creditPromotionAutoSize(amount: 100, currency: "NOK", theme: .automatic))
    }

    func testMakeConfiguration_styleFlowsThroughForBothVariants() {
        let style = KlarnaMessagingPlacementStyle(textAlignment: .trailing, textColor: .blue)
        XCTAssertEqual(
            Factory.makeConfiguration(placementType: badge, theme: nil, amount: 100, currency: "USD", style: style),
            .creditPromotionBadge(amount: 100, currency: "USD", theme: nil, style: style)
        )
        XCTAssertEqual(
            Factory.makeConfiguration(placementType: autoSize, theme: nil, amount: 100, currency: "USD", style: style),
            .creditPromotionAutoSize(amount: 100, currency: "USD", theme: nil, style: style)
        )
    }

    // MARK: - createPlacementView

    func testCreatePlacementView_returnsNilForInvalidKlarnaObject() {
        // Any non-Klarna object should cause the factory to return nil rather than crash.
        let invalidKlarna = NSObject()
        let view = KlarnaMessagingPlacementViewFactory.createPlacementView(
            klarna: invalidKlarna,
            placementType: autoSize,
            theme: "automatic",
            amount: 1000,
            currency: "USD",
            textAlignment: "",
            badgeAlignment: "",
            fontFamily: "",
            fontSize: 0,
            textColor: nil,
            loadFont: { _, _ in nil }
        )
        XCTAssertNil(view)
    }
}
