import Foundation
import UIKit
import KlarnaNetworkMessaging
import KlarnaNetworkCore
import KlarnaCore
@_spi(RNKlarnaNetworkCore) import react_native_klarna_network_core

enum PlacementType: String {
    case autoSize = "CreditPromotionAutoSize"
    case badge = "CreditPromotionBadge"

    init(rawString: String?) {
        self = PlacementType(rawValue: rawString ?? "") ?? .autoSize
    }
}

@objc(KlarnaMessagingPlacementViewFactory)
public class KlarnaMessagingPlacementViewFactory: NSObject {

    @objc public static let defaultPlacementType = PlacementType.autoSize.rawValue

    /// The SDK's text size, used when a font family is set without a size.
    static let defaultFontSize: CGFloat = 14

    @objc public static func resolveKlarna(instanceId: String) -> AnyObject? {
        return KlarnaNetworkCoreModuleImpl.getInstance(instanceId: instanceId)
    }

    static func parseTheme(_ value: String) -> KlarnaTheme? {
        switch value {
        case "light": return .light
        case "dark": return .dark
        case "automatic": return .automatic
        default: return nil
        }
    }

    static func parseTextAlignment(_ value: String) -> KlarnaMessagingTextAlignment? {
        switch value {
        case "start": return .leading
        case "center": return .center
        case "end": return .trailing
        default: return nil
        }
    }

    static func parseBadgeAlignment(_ value: String) -> KlarnaMessagingBadgeAlignment? {
        switch value {
        case "start": return .leading
        case "end": return .trailing
        case "startOfText": return .leadingOfText
        default: return nil
        }
    }

    /// True when the props set a font family or a valid font size. The placement then gets a font
    /// scaled with the system text size, which the SDK doesn't update when that size changes.
    @objc public static func usesScaledFont(fontFamily: String, fontSize: CGFloat) -> Bool {
        !fontFamily.isEmpty || isValidFontSize(fontSize)
    }

    private static func isValidFontSize(_ fontSize: CGFloat) -> Bool {
        fontSize.isFinite && fontSize > 0
    }

    /// Builds the placement font, or returns nil when neither a family nor a valid size is set.
    /// A missing size is 14 and a family `loadFont` can't find gives the system font. The font
    /// is scaled with the text size of `traitCollection`, or with the app's when it's nil.
    static func makeFont(
        fontFamily: String,
        fontSize: CGFloat,
        traitCollection: UITraitCollection? = nil,
        loadFont: (String, CGFloat) -> UIFont?
    ) -> UIFont? {
        guard usesScaledFont(fontFamily: fontFamily, fontSize: fontSize) else { return nil }
        let size = isValidFontSize(fontSize) ? fontSize : defaultFontSize
        let family = fontFamily.isEmpty ? nil : fontFamily
        let base = family.flatMap { loadFont($0, size) } ?? UIFont.systemFont(ofSize: size)
        return UIFontMetrics.default.scaledFont(for: base, compatibleWith: traitCollection)
    }

    /// Builds the SDK style from the style props, or returns nil when none is set.
    static func makeStyle(
        textAlignment: String,
        badgeAlignment: String,
        fontFamily: String,
        fontSize: CGFloat,
        textColor: UIColor?,
        loadFont: (String, CGFloat) -> UIFont?
    ) -> KlarnaMessagingPlacementStyle? {
        let parsedTextAlignment = parseTextAlignment(textAlignment)
        let parsedBadgeAlignment = parseBadgeAlignment(badgeAlignment)
        let font = makeFont(fontFamily: fontFamily, fontSize: fontSize, loadFont: loadFont)
        if parsedTextAlignment == nil, parsedBadgeAlignment == nil, font == nil, textColor == nil {
            return nil
        }
        return KlarnaMessagingPlacementStyle(
            textAlignment: parsedTextAlignment,
            badgeAlignment: parsedBadgeAlignment,
            font: font,
            textColor: textColor
        )
    }

    static func makeConfiguration(
        placementType: String,
        theme: KlarnaTheme?,
        amount: Int64,
        currency: String,
        style: KlarnaMessagingPlacementStyle? = nil
    ) -> KlarnaMessagingPlacementConfiguration {
        let intAmount = Int(amount)
        switch PlacementType(rawString: placementType) {
        case .badge:
            return .creditPromotionBadge(amount: intAmount, currency: currency, theme: theme, style: style)
        case .autoSize:
            return .creditPromotionAutoSize(amount: intAmount, currency: currency, theme: theme, style: style)
        }
    }

    @objc public static func createPlacementView(
        klarna: AnyObject,
        placementType: String,
        theme: String,
        amount: Int64,
        currency: String,
        textAlignment: String,
        badgeAlignment: String,
        fontFamily: String,
        fontSize: CGFloat,
        textColor: UIColor?,
        loadFont: (String, CGFloat) -> UIFont?
    ) -> UIView? {
        guard let klarnaInstance = klarna as? Klarna else {
            return nil
        }

        let parsedTheme = parseTheme(theme)
        let style = makeStyle(
            textAlignment: textAlignment,
            badgeAlignment: badgeAlignment,
            fontFamily: fontFamily,
            fontSize: fontSize,
            textColor: textColor,
            loadFont: loadFont
        )
        let configuration = makeConfiguration(
            placementType: placementType,
            theme: parsedTheme,
            amount: amount,
            currency: currency,
            style: style
        )
        let view = KlarnaMessagingPlacementView(klarna: klarnaInstance, configuration: configuration)
        // Align the trait collection with the explicit theme so the SDK's
        // trait-driven colors don't conflict with theme-driven colors when the
        // JS prop opposes the phone's system mode (e.g. theme=dark on a light phone).
        switch parsedTheme {
        case .light:
            view.overrideUserInterfaceStyle = .light
        case .dark:
            view.overrideUserInterfaceStyle = .dark
        default:
            view.overrideUserInterfaceStyle = .unspecified
        }
        return view
    }
}
