package com.klarna.mobile.sdk.reactnative.klarnanetwork.messaging

import android.graphics.Typeface
import androidx.annotation.ColorInt
import com.klarna.mobile.sdk.api.KlarnaTheme
import com.klarna.mobile.sdk.klarna.network.messaging.api.KlarnaMessagingBadgeAlignment
import com.klarna.mobile.sdk.klarna.network.messaging.api.KlarnaMessagingPlacementConfiguration
import com.klarna.mobile.sdk.klarna.network.messaging.api.KlarnaMessagingPlacementStyle
import com.klarna.mobile.sdk.klarna.network.messaging.api.KlarnaMessagingTextAlignment

internal enum class PlacementType(val value: String) {
    AUTO_SIZE("CreditPromotionAutoSize"),
    BADGE("CreditPromotionBadge");

    companion object {
        fun fromString(value: String?): PlacementType =
            entries.find { it.value == value } ?: AUTO_SIZE
    }
}

/**
 * The style props of one view as React Native sent them. `null`, an empty string and a font size
 * of 0 mean "not set".
 */
internal data class StyleProps(
    var textAlignment: String? = null,
    var badgeAlignment: String? = null,
    var fontFamily: String? = null,
    var fontSize: Float = 0f,
    @ColorInt var textColor: Int? = null,
)

internal object KlarnaMessagingViewManagerHelpers {

    fun parseTheme(value: String?): KlarnaTheme? = when (value) {
        "light" -> KlarnaTheme.LIGHT
        "dark" -> KlarnaTheme.DARK
        "automatic" -> KlarnaTheme.AUTOMATIC
        else -> null
    }

    fun parseTextAlignment(value: String?): KlarnaMessagingTextAlignment? = when (value) {
        "start" -> KlarnaMessagingTextAlignment.START
        "center" -> KlarnaMessagingTextAlignment.CENTER
        "end" -> KlarnaMessagingTextAlignment.END
        else -> null
    }

    fun parseBadgeAlignment(value: String?): KlarnaMessagingBadgeAlignment? = when (value) {
        "start" -> KlarnaMessagingBadgeAlignment.START
        "end" -> KlarnaMessagingBadgeAlignment.END
        "startOfText" -> KlarnaMessagingBadgeAlignment.START_OF_TEXT
        else -> null
    }

    /**
     * Builds the SDK style from the view's style props, or returns null when none is set.
     * [loadFont] turns a font family name into a typeface.
     */
    fun buildStyle(
        props: StyleProps,
        loadFont: (String) -> Typeface?
    ): KlarnaMessagingPlacementStyle? {
        val textAlignment = parseTextAlignment(props.textAlignment)
        val badgeAlignment = parseBadgeAlignment(props.badgeAlignment)
        val font = props.fontFamily?.takeIf { it.isNotEmpty() }?.let(loadFont)
        val fontSize = props.fontSize.takeIf { it > 0f && it.isFinite() }
        val textColor = props.textColor
        if (listOf(textAlignment, badgeAlignment, font, fontSize, textColor).all { it == null }) return null
        return KlarnaMessagingPlacementStyle(
            textAlignment = textAlignment,
            badgeAlignment = badgeAlignment,
            font = font,
            fontSize = fontSize,
            textColor = textColor
        )
    }

    fun parseAmount(value: String?): Long? {
        if (value.isNullOrEmpty()) return null
        return value.toLongOrNull()
    }

    fun resolvePlacementType(value: String?): PlacementType =
        PlacementType.fromString(value)

    fun buildConfiguration(
        placementType: String?,
        theme: KlarnaTheme?,
        amount: Long,
        currency: String,
        style: KlarnaMessagingPlacementStyle?
    ): KlarnaMessagingPlacementConfiguration =
        when (resolvePlacementType(placementType)) {
            PlacementType.BADGE ->
                KlarnaMessagingPlacementConfiguration.CreditPromotionBadge(theme, amount, currency, style)
            PlacementType.AUTO_SIZE ->
                KlarnaMessagingPlacementConfiguration.CreditPromotionAutoSize(theme, amount, currency, style)
        }

    /**
     * Returns true when an incoming height report should be dispatched
     * (i.e. it differs from the last value already reported).
     */
    fun shouldReportHeight(lastReported: Int?, newHeightDp: Int): Boolean =
        newHeightDp > 0 && lastReported != newHeightDp
}
