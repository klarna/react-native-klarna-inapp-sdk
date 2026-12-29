import { type ColorValue, processColor } from 'react-native';
import type { KlarnaMessagingError } from './types/KlarnaMessagingError';
import type { KlarnaMessagingPlacementStyle } from './types/KlarnaMessagingPlacementStyle';

interface NextHeightInput {
  readonly rawHeight: string;
  readonly prevHeight: number;
  readonly hasError: boolean;
  readonly isFirstResize?: boolean;
}

/**
 * Derives the next view height from a native `onResized` event. Returns
 * `null` (skip update) when the view is in an error state, the raw value
 * is empty/non-finite/negative, or the height hasn't actually changed.
 *
 * On the first resize, height 0 is accepted so the view can collapse when
 * native reports no content. Subsequent 0→0 duplicates are still skipped.
 */
export function nextHeightOnResize({
  rawHeight,
  prevHeight,
  hasError,
  isFirstResize,
}: NextHeightInput): number | null {
  if (hasError) {
    return null;
  }
  if (rawHeight.trim() === '') {
    return null;
  }
  const parsed = Number(rawHeight);
  if (!Number.isFinite(parsed) || parsed < 0) {
    return null;
  }
  if (parsed === prevHeight && !isFirstResize) {
    return null;
  }
  return parsed;
}

/** Extracts a `KlarnaMessagingError` from the nested native event payload. */
export function errorFromNativeEvent(event: {
  readonly error: { readonly message: string; readonly name: string };
}): KlarnaMessagingError {
  return {
    message: event.error.message,
    name: event.error.name,
  };
}

/** The style fields as separate native props. */
export interface NativeStyleProps {
  readonly textAlignment: string;
  readonly badgeAlignment: string;
  readonly fontFamily: string;
  readonly fontSize: number;
  readonly textColor: ColorValue | undefined;
}

/**
 * Flattens a placement style into the native props. An unset string becomes
 * `''` and an unset font size `0`, which native reads as "not set". A font
 * size that isn't positive and finite counts as unset.
 */
export function nativeStyleProps(
  style: KlarnaMessagingPlacementStyle | undefined
): NativeStyleProps {
  const fontSize = style?.fontSize;
  return {
    textAlignment: style?.textAlignment ?? '',
    badgeAlignment: style?.badgeAlignment ?? '',
    fontFamily: style?.fontFamily ?? '',
    fontSize:
      typeof fontSize === 'number' && Number.isFinite(fontSize) && fontSize > 0
        ? fontSize
        : 0,
    textColor: style?.textColor,
  };
}

/**
 * Returns true when two styles produce different native props. Colors are
 * compared on their processed value, so a style object or `PlatformColor(...)`
 * created again on every render doesn't count as a change.
 */
export function styleChanged(
  prev: KlarnaMessagingPlacementStyle | undefined,
  next: KlarnaMessagingPlacementStyle | undefined
): boolean {
  const a = nativeStyleProps(prev);
  const b = nativeStyleProps(next);
  return (
    a.textAlignment !== b.textAlignment ||
    a.badgeAlignment !== b.badgeAlignment ||
    a.fontFamily !== b.fontFamily ||
    a.fontSize !== b.fontSize ||
    !sameColor(a.textColor, b.textColor)
  );
}

function sameColor(
  a: ColorValue | undefined,
  b: ColorValue | undefined
): boolean {
  if (a === b) {
    return true;
  }
  // Platform and dynamic colors process to plain objects, so compare them by
  // content rather than by reference.
  return (
    JSON.stringify(processColor(a) ?? null) ===
    JSON.stringify(processColor(b) ?? null)
  );
}
