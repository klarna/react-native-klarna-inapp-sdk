package com.klarna.mobile.sdk.reactnative.klarnanetwork.messaging

import android.graphics.Typeface
import com.klarna.mobile.sdk.reactnative.klarnanetwork.messaging.KlarnaMessagingViewManagerHelpers.buildConfiguration
import com.klarna.mobile.sdk.reactnative.klarnanetwork.messaging.KlarnaMessagingViewManagerHelpers.buildStyle
import com.klarna.mobile.sdk.reactnative.klarnanetwork.messaging.KlarnaMessagingViewManagerHelpers.parseAmount
import com.klarna.mobile.sdk.reactnative.klarnanetwork.messaging.KlarnaMessagingViewManagerHelpers.parseBadgeAlignment
import com.klarna.mobile.sdk.reactnative.klarnanetwork.messaging.KlarnaMessagingViewManagerHelpers.parseTextAlignment
import com.klarna.mobile.sdk.reactnative.klarnanetwork.messaging.KlarnaMessagingViewManagerHelpers.parseTheme
import com.klarna.mobile.sdk.reactnative.klarnanetwork.messaging.KlarnaMessagingViewManagerHelpers.resolvePlacementType
import com.klarna.mobile.sdk.reactnative.klarnanetwork.messaging.KlarnaMessagingViewManagerHelpers.shouldReportHeight
import com.klarna.mobile.sdk.api.KlarnaTheme
import com.klarna.mobile.sdk.klarna.network.messaging.api.KlarnaMessagingBadgeAlignment
import com.klarna.mobile.sdk.klarna.network.messaging.api.KlarnaMessagingPlacementConfiguration
import com.klarna.mobile.sdk.klarna.network.messaging.api.KlarnaMessagingPlacementStyle
import com.klarna.mobile.sdk.klarna.network.messaging.api.KlarnaMessagingTextAlignment
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test
import org.mockito.Mockito

class KlarnaMessagingViewManagerHelpersTest {

    // MARK: - parseTheme

    @Test
    fun parseTheme_light() {
        assertEquals(KlarnaTheme.LIGHT, parseTheme("light"))
    }

    @Test
    fun parseTheme_dark() {
        assertEquals(KlarnaTheme.DARK, parseTheme("dark"))
    }

    @Test
    fun parseTheme_automatic() {
        assertEquals(KlarnaTheme.AUTOMATIC, parseTheme("automatic"))
    }

    @Test
    fun parseTheme_nullInput_returnsNull() {
        assertNull(parseTheme(null))
    }

    @Test
    fun parseTheme_unknownValue_returnsNull() {
        assertNull(parseTheme("neon"))
    }

    @Test
    fun parseTheme_isCaseSensitive() {
        // Contract is lowercase only; uppercase should not match.
        assertNull(parseTheme("LIGHT"))
        assertNull(parseTheme("Light"))
    }

    @Test
    fun parseTheme_emptyString_returnsNull() {
        assertNull(parseTheme(""))
    }

    // MARK: - parseTextAlignment

    @Test
    fun parseTextAlignment_start() {
        assertEquals(KlarnaMessagingTextAlignment.START, parseTextAlignment("start"))
    }

    @Test
    fun parseTextAlignment_center() {
        assertEquals(KlarnaMessagingTextAlignment.CENTER, parseTextAlignment("center"))
    }

    @Test
    fun parseTextAlignment_end() {
        assertEquals(KlarnaMessagingTextAlignment.END, parseTextAlignment("end"))
    }

    @Test
    fun parseTextAlignment_nullInput_returnsNull() {
        assertNull(parseTextAlignment(null))
    }

    @Test
    fun parseTextAlignment_emptyString_returnsNull() {
        // JS sends '' when the field is not set.
        assertNull(parseTextAlignment(""))
    }

    @Test
    fun parseTextAlignment_unknownValue_returnsNull() {
        assertNull(parseTextAlignment("justify"))
    }

    @Test
    fun parseTextAlignment_isCaseSensitive() {
        assertNull(parseTextAlignment("START"))
        assertNull(parseTextAlignment("Center"))
    }

    // MARK: - parseBadgeAlignment

    @Test
    fun parseBadgeAlignment_start() {
        assertEquals(KlarnaMessagingBadgeAlignment.START, parseBadgeAlignment("start"))
    }

    @Test
    fun parseBadgeAlignment_end() {
        assertEquals(KlarnaMessagingBadgeAlignment.END, parseBadgeAlignment("end"))
    }

    @Test
    fun parseBadgeAlignment_startOfText() {
        assertEquals(KlarnaMessagingBadgeAlignment.START_OF_TEXT, parseBadgeAlignment("startOfText"))
    }

    @Test
    fun parseBadgeAlignment_nullInput_returnsNull() {
        assertNull(parseBadgeAlignment(null))
    }

    @Test
    fun parseBadgeAlignment_emptyString_returnsNull() {
        assertNull(parseBadgeAlignment(""))
    }

    @Test
    fun parseBadgeAlignment_unknownValue_returnsNull() {
        // A text alignment value is not a badge alignment.
        assertNull(parseBadgeAlignment("center"))
    }

    @Test
    fun parseBadgeAlignment_isCaseSensitive() {
        assertNull(parseBadgeAlignment("START_OF_TEXT"))
        assertNull(parseBadgeAlignment("startoftext"))
    }

    // MARK: - buildStyle

    private val noFont: (String) -> Typeface? = { error("loadFont must not be called") }

    @Test
    fun buildStyle_allFieldsSet_carriesEveryValue() {
        val typeface = Mockito.mock(Typeface::class.java)
        var requestedFamily: String? = null

        val style = buildStyle(
            StyleProps(
                textAlignment = "center",
                badgeAlignment = "startOfText",
                fontFamily = "Pacifico",
                fontSize = 18f,
                textColor = 0xFF336699.toInt(),
            )
        ) { family ->
            requestedFamily = family
            typeface
        }

        assertNotNull(style)
        assertEquals(KlarnaMessagingTextAlignment.CENTER, style!!.textAlignment)
        assertEquals(KlarnaMessagingBadgeAlignment.START_OF_TEXT, style.badgeAlignment)
        assertSame(typeface, style.font)
        assertEquals("Pacifico", requestedFamily)
        assertEquals(18f, style.fontSize)
        assertEquals(0xFF336699.toInt(), style.textColor)
    }

    @Test
    fun buildStyle_nothingSet_returnsNull() {
        assertNull(buildStyle(StyleProps(), noFont))
    }

    @Test
    fun buildStyle_emptyStrings_returnsNull() {
        assertNull(buildStyle(StyleProps(textAlignment = "", badgeAlignment = "", fontFamily = ""), noFont))
    }

    @Test
    fun buildStyle_onlyUnknownAlignments_returnsNull() {
        assertNull(buildStyle(StyleProps(textAlignment = "justify", badgeAlignment = "middle"), noFont))
    }

    @Test
    fun buildStyle_onlyTextAlignment_leavesTheRestUnset() {
        val style = buildStyle(StyleProps(textAlignment = "end"), noFont)!!

        assertEquals(KlarnaMessagingTextAlignment.END, style.textAlignment)
        assertNull(style.badgeAlignment)
        assertNull(style.font)
        assertNull(style.fontSize)
        assertNull(style.textColor)
    }

    @Test
    fun buildStyle_onlyBadgeAlignment_isAStyle() {
        val style = buildStyle(StyleProps(badgeAlignment = "end"), noFont)!!
        assertEquals(KlarnaMessagingBadgeAlignment.END, style.badgeAlignment)
        assertNull(style.textAlignment)
    }

    @Test
    fun buildStyle_onlyFontSize_isAStyle() {
        val style = buildStyle(StyleProps(fontSize = 12.5f), noFont)!!
        assertEquals(12.5f, style.fontSize)
        assertNull(style.font)
    }

    @Test
    fun buildStyle_onlyTextColor_isAStyle() {
        // Transparent black is 0, which is still a set color.
        val style = buildStyle(StyleProps(textColor = 0), noFont)!!
        assertEquals(0, style.textColor)
    }

    @Test
    fun buildStyle_onlyFontFamily_isAStyle() {
        val typeface = Mockito.mock(Typeface::class.java)
        val style = buildStyle(StyleProps(fontFamily = "Pacifico")) { typeface }!!
        assertSame(typeface, style.font)
        assertNull(style.fontSize)
    }

    @Test
    fun buildStyle_fontThatCannotBeLoaded_isUnset() {
        assertNull(buildStyle(StyleProps(fontFamily = "Missing")) { null })
    }

    @Test
    fun buildStyle_invalidFontSizes_areUnset() {
        for (size in listOf(0f, -1f, Float.NaN, Float.POSITIVE_INFINITY, Float.NEGATIVE_INFINITY)) {
            assertNull("fontSize $size", buildStyle(StyleProps(fontSize = size), noFont))
        }
    }

    @Test
    fun buildStyle_invalidFontSize_keepsTheOtherFields() {
        val style = buildStyle(StyleProps(textAlignment = "start", fontSize = -4f), noFont)!!
        assertEquals(KlarnaMessagingTextAlignment.START, style.textAlignment)
        assertNull(style.fontSize)
    }

    // MARK: - parseAmount

    @Test
    fun parseAmount_validInteger() {
        assertEquals(12345L, parseAmount("12345"))
    }

    @Test
    fun parseAmount_zero() {
        assertEquals(0L, parseAmount("0"))
    }

    @Test
    fun parseAmount_negative() {
        assertEquals(-500L, parseAmount("-500"))
    }

    @Test
    fun parseAmount_null_returnsNull() {
        assertNull(parseAmount(null))
    }

    @Test
    fun parseAmount_empty_returnsNull() {
        assertNull(parseAmount(""))
    }

    @Test
    fun parseAmount_nonNumeric_returnsNull() {
        assertNull(parseAmount("abc"))
    }

    @Test
    fun parseAmount_fractional_returnsNull() {
        // Amounts are minor units (integers). Decimals must be rejected.
        assertNull(parseAmount("12.5"))
    }

    @Test
    fun parseAmount_overflow_returnsNull() {
        // Larger than Long.MAX_VALUE.
        assertNull(parseAmount("99999999999999999999"))
    }

    // MARK: - resolvePlacementType

    @Test
    fun resolvePlacementType_badge_returnsBadge() {
        assertEquals(PlacementType.BADGE, resolvePlacementType("CreditPromotionBadge"))
    }

    @Test
    fun resolvePlacementType_autoSize_returnsAutoSize() {
        assertEquals(PlacementType.AUTO_SIZE, resolvePlacementType("CreditPromotionAutoSize"))
    }

    @Test
    fun resolvePlacementType_null_defaultsToAutoSize() {
        assertEquals(PlacementType.AUTO_SIZE, resolvePlacementType(null))
    }

    @Test
    fun resolvePlacementType_unknown_defaultsToAutoSize() {
        assertEquals(PlacementType.AUTO_SIZE, resolvePlacementType("SomethingElse"))
    }

    @Test
    fun resolvePlacementType_caseSensitive() {
        // Only exact "CreditPromotionBadge" returns badge.
        assertEquals(PlacementType.AUTO_SIZE, resolvePlacementType("creditpromotionbadge"))
    }

    // MARK: - buildConfiguration

    @Test
    fun buildConfiguration_badge_returnsBadgeConfiguration() {
        val config = buildConfiguration("CreditPromotionBadge", KlarnaTheme.LIGHT, 1000L, "USD", null)
        assertTrue(
            "Expected CreditPromotionBadge but got ${config::class.simpleName}",
            config is KlarnaMessagingPlacementConfiguration.CreditPromotionBadge
        )
    }

    @Test
    fun buildConfiguration_autoSize_returnsAutoSizeConfiguration() {
        val config = buildConfiguration("CreditPromotionAutoSize", KlarnaTheme.DARK, 2000L, "EUR", null)
        assertTrue(
            "Expected CreditPromotionAutoSize but got ${config::class.simpleName}",
            config is KlarnaMessagingPlacementConfiguration.CreditPromotionAutoSize
        )
    }

    @Test
    fun buildConfiguration_null_defaultsToAutoSize() {
        val config = buildConfiguration(null, null, 100L, "SEK", null)
        assertTrue(config is KlarnaMessagingPlacementConfiguration.CreditPromotionAutoSize)
    }

    @Test
    fun buildConfiguration_unknown_defaultsToAutoSize() {
        val config = buildConfiguration("UnknownType", null, 100L, "SEK", null)
        assertTrue(config is KlarnaMessagingPlacementConfiguration.CreditPromotionAutoSize)
    }

    @Test
    fun buildConfiguration_passesNullThroughWhenThemeIsNull() {
        // Should not throw when theme is null.
        val config = buildConfiguration("CreditPromotionBadge", null, 100L, "GBP", null)
        assertTrue(config is KlarnaMessagingPlacementConfiguration.CreditPromotionBadge)
    }

    @Test
    fun buildConfiguration_badge_carriesStyle() {
        val style = KlarnaMessagingPlacementStyle(textAlignment = KlarnaMessagingTextAlignment.END)
        val config = buildConfiguration("CreditPromotionBadge", null, 100L, "USD", style)
        assertSame(style, config.style)
    }

    @Test
    fun buildConfiguration_autoSize_carriesStyle() {
        val style = KlarnaMessagingPlacementStyle(fontSize = 20f)
        val config = buildConfiguration("CreditPromotionAutoSize", null, 100L, "USD", style)
        assertSame(style, config.style)
    }

    @Test
    fun buildConfiguration_withoutStyle_hasNoStyle() {
        assertNull(buildConfiguration("CreditPromotionBadge", null, 100L, "USD", null).style)
        assertNull(buildConfiguration("CreditPromotionAutoSize", null, 100L, "USD", null).style)
    }

    // MARK: - shouldReportHeight

    @Test
    fun shouldReportHeight_firstReport_isReported() {
        assertTrue(shouldReportHeight(null, 100))
    }

    @Test
    fun shouldReportHeight_changedHeight_isReported() {
        assertTrue(shouldReportHeight(100, 150))
    }

    @Test
    fun shouldReportHeight_sameHeight_isSkipped() {
        assertFalse(shouldReportHeight(100, 100))
    }

    @Test
    fun shouldReportHeight_zero_isSkipped() {
        assertFalse(shouldReportHeight(null, 0))
    }

    @Test
    fun shouldReportHeight_negative_isSkipped() {
        assertFalse(shouldReportHeight(null, -10))
    }

    @Test
    fun shouldReportHeight_zeroAfterValidHeight_isSkipped() {
        // A spurious 0 report must not clobber a previously reported height.
        assertFalse(shouldReportHeight(100, 0))
    }
}
