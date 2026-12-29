import type { ColorValue } from 'react-native';

/**
 * Horizontal alignment of a placement's text and of the lines inside it. `Start` and `End` follow
 * the layout direction, whatever the direction of the text itself.
 */
export enum KlarnaMessagingTextAlignment {
  /** The text and its lines are aligned to the start edge of the placement. */
  Start = 'start',
  /** The text and its lines are centered in the placement. */
  Center = 'center',
  /** The text and its lines are aligned to the end edge of the placement. */
  End = 'end',
}

/**
 * Horizontal position of the Klarna badge in a placement. `Start` and `End` follow the layout
 * direction.
 */
export enum KlarnaMessagingBadgeAlignment {
  /** The badge sits at the start edge of the placement. */
  Start = 'start',
  /** The badge sits at the end edge of the placement. */
  End = 'end',
  /** The badge sits right before the text, and the two move together. */
  StartOfText = 'startOfText',
}

/**
 * Styling of a messaging placement. A property left unset keeps the placement's default.
 *
 * The style has no background color. The placement is transparent, so set the background with the
 * `style` prop of `KlarnaMessagingPlacementView`.
 */
export interface KlarnaMessagingPlacementStyle {
  /**
   * Position of the text and alignment of its lines. By default `CreditPromotionAutoSize` is
   * centered and `CreditPromotionBadge` is aligned to the start.
   */
  readonly textAlignment?: KlarnaMessagingTextAlignment;
  /**
   * Position of the Klarna badge. Defaults to `KlarnaMessagingBadgeAlignment.StartOfText`. Only
   * `CreditPromotionBadge` has a badge; other placements ignore it.
   */
  readonly badgeAlignment?: KlarnaMessagingBadgeAlignment;
  /**
   * Font family of the text: the name of a font your app has already registered, the same name you
   * use in a `<Text>` style. Defaults to the SDK's text font on Android and the system font on iOS.
   * If the font can't be found, the system font is used, as in a `<Text>` style.
   */
  readonly fontFamily?: string;
  /**
   * Size of the text, in sp on Android and pt on iOS. Defaults to 14. A size that isn't positive and
   * finite counts as unset.
   *
   * On iOS, a placement with `fontFamily` or `fontSize` set follows the system text size.
   */
  readonly fontSize?: number;
  /**
   * Color of the text and its links. Defaults to the color of the placement's theme. A fixed color
   * doesn't follow dark mode.
   */
  readonly textColor?: ColorValue;
}
