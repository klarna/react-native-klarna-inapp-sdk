import { DynamicColorIOS, PlatformColor } from 'react-native';
import {
  errorFromNativeEvent,
  nativeStyleProps,
  nextHeightOnResize,
  styleChanged,
} from '../internal';
import {
  KlarnaMessagingBadgeAlignment,
  KlarnaMessagingTextAlignment,
} from '../types/KlarnaMessagingPlacementStyle';

// ---------------------------------------------------------------------------
// nextHeightOnResize
// ---------------------------------------------------------------------------

describe('nextHeightOnResize', () => {
  // -- Happy path --

  it('returns the parsed height when it differs from the previous height', () => {
    expect(
      nextHeightOnResize({ rawHeight: '120', prevHeight: 0, hasError: false })
    ).toBe(120);
  });

  it('parses fractional heights as numbers', () => {
    expect(
      nextHeightOnResize({ rawHeight: '87.5', prevHeight: 0, hasError: false })
    ).toBe(87.5);
  });

  it('accepts zero as a valid new height when previous height was non-zero', () => {
    expect(
      nextHeightOnResize({ rawHeight: '0', prevHeight: 42, hasError: false })
    ).toBe(0);
  });

  // -- Dedup --

  it('returns null when the new height equals the previous height', () => {
    expect(
      nextHeightOnResize({ rawHeight: '80', prevHeight: 80, hasError: false })
    ).toBeNull();
  });

  it('returns null when both previous and new heights are 0 (subsequent dedup)', () => {
    expect(
      nextHeightOnResize({ rawHeight: '0', prevHeight: 0, hasError: false })
    ).toBeNull();
  });

  // -- isFirstResize --

  it('accepts height 0 on first resize so the view collapses for no-content', () => {
    expect(
      nextHeightOnResize({
        rawHeight: '0',
        prevHeight: 0,
        hasError: false,
        isFirstResize: true,
      })
    ).toBe(0);
  });

  it('still deduplicates 0→0 when isFirstResize is false', () => {
    expect(
      nextHeightOnResize({
        rawHeight: '0',
        prevHeight: 0,
        hasError: false,
        isFirstResize: false,
      })
    ).toBeNull();
  });

  it('isFirstResize defaults to false when omitted', () => {
    expect(
      nextHeightOnResize({ rawHeight: '0', prevHeight: 0, hasError: false })
    ).toBeNull();
  });

  // -- NaN guard --

  it('returns null when rawHeight is not a number', () => {
    expect(
      nextHeightOnResize({
        rawHeight: 'not-a-number',
        prevHeight: 0,
        hasError: false,
      })
    ).toBeNull();
  });

  it('returns null when rawHeight is an empty string', () => {
    expect(
      nextHeightOnResize({ rawHeight: '', prevHeight: 10, hasError: false })
    ).toBeNull();
  });

  it('returns null when rawHeight is whitespace only', () => {
    expect(
      nextHeightOnResize({ rawHeight: '   ', prevHeight: 10, hasError: false })
    ).toBeNull();
  });

  it('returns null when rawHeight is a non-numeric string', () => {
    expect(
      nextHeightOnResize({ rawHeight: 'abc', prevHeight: 10, hasError: false })
    ).toBeNull();
  });

  // -- Error gate --

  it('returns null when hasError is true, regardless of height', () => {
    expect(
      nextHeightOnResize({ rawHeight: '200', prevHeight: 0, hasError: true })
    ).toBeNull();
  });

  it('error gate takes precedence over a valid height change', () => {
    expect(
      nextHeightOnResize({ rawHeight: '150', prevHeight: 100, hasError: true })
    ).toBeNull();
  });

  it('error gate takes precedence over NaN input', () => {
    expect(
      nextHeightOnResize({
        rawHeight: 'garbage',
        prevHeight: 0,
        hasError: true,
      })
    ).toBeNull();
  });
});

// ---------------------------------------------------------------------------
// errorFromNativeEvent
// ---------------------------------------------------------------------------

describe('errorFromNativeEvent', () => {
  it('extracts message and name from the native event payload', () => {
    const result = errorFromNativeEvent({
      error: { message: 'boom', name: 'RenderFailed' },
    });
    expect(result).toEqual({ message: 'boom', name: 'RenderFailed' });
  });

  it('returns a plain object (not a frozen native event reference)', () => {
    const input = { error: { message: 'm', name: 'n' } };
    const result = errorFromNativeEvent(input);
    expect(result).not.toBe(input.error);
  });

  it('preserves empty strings as-is', () => {
    expect(errorFromNativeEvent({ error: { message: '', name: '' } })).toEqual({
      message: '',
      name: '',
    });
  });
});

// ---------------------------------------------------------------------------
// nativeStyleProps
// ---------------------------------------------------------------------------

describe('nativeStyleProps', () => {
  const unset = {
    textAlignment: '',
    badgeAlignment: '',
    fontFamily: '',
    fontSize: 0,
    textColor: undefined,
  };

  it('passes every set field through', () => {
    expect(
      nativeStyleProps({
        textAlignment: KlarnaMessagingTextAlignment.Center,
        badgeAlignment: KlarnaMessagingBadgeAlignment.End,
        fontFamily: 'Pacifico',
        fontSize: 16.5,
        textColor: '#336699',
      })
    ).toEqual({
      textAlignment: 'center',
      badgeAlignment: 'end',
      fontFamily: 'Pacifico',
      fontSize: 16.5,
      textColor: '#336699',
    });
  });

  it('marks every field as unset when there is no style', () => {
    expect(nativeStyleProps(undefined)).toEqual(unset);
  });

  it('marks every field as unset for an empty style', () => {
    expect(nativeStyleProps({})).toEqual(unset);
  });

  it('keeps the set fields and marks the rest as unset', () => {
    expect(nativeStyleProps({ fontFamily: 'Pacifico' })).toEqual({
      ...unset,
      fontFamily: 'Pacifico',
    });
  });

  it.each([0, -1, NaN, Infinity, -Infinity])(
    'treats font size %p as unset',
    (fontSize) => {
      expect(nativeStyleProps({ fontSize }).fontSize).toBe(0);
    }
  );

  it('treats a font size that is not a number as unset', () => {
    expect(nativeStyleProps({ fontSize: '16' as any }).fontSize).toBe(0);
  });

  it('keeps a small positive font size', () => {
    expect(nativeStyleProps({ fontSize: 0.5 }).fontSize).toBe(0.5);
  });

  it('passes a platform color through unchanged', () => {
    const color = PlatformColor('labelColor');
    expect(nativeStyleProps({ textColor: color }).textColor).toBe(color);
  });
});

// ---------------------------------------------------------------------------
// styleChanged
// ---------------------------------------------------------------------------

describe('styleChanged', () => {
  const full = {
    textAlignment: KlarnaMessagingTextAlignment.Center,
    badgeAlignment: KlarnaMessagingBadgeAlignment.StartOfText,
    fontFamily: 'Pacifico',
    fontSize: 16,
    textColor: '#336699',
  };

  it('is false for the same object', () => {
    expect(styleChanged(full, full)).toBe(false);
  });

  it('is false for an equal style in a new object', () => {
    expect(styleChanged(full, { ...full })).toBe(false);
  });

  it('is false between no style and an empty style', () => {
    expect(styleChanged(undefined, {})).toBe(false);
    expect(styleChanged({}, undefined)).toBe(false);
  });

  it('is false between two invalid font sizes', () => {
    expect(styleChanged({ fontSize: -1 }, { fontSize: NaN })).toBe(false);
  });

  it.each([
    ['textAlignment', { textAlignment: KlarnaMessagingTextAlignment.End }],
    ['badgeAlignment', { badgeAlignment: KlarnaMessagingBadgeAlignment.End }],
    ['fontFamily', { fontFamily: 'Roboto' }],
    ['fontSize', { fontSize: 17 }],
    ['textColor', { textColor: '#000000' }],
  ])('is true when %s changes', (_, change) => {
    expect(styleChanged(full, { ...full, ...change })).toBe(true);
  });

  it('is true when a style is added or removed', () => {
    expect(styleChanged(undefined, { fontSize: 16 })).toBe(true);
    expect(styleChanged({ fontSize: 16 }, undefined)).toBe(true);
  });

  it('is false for the same color written in another format', () => {
    expect(styleChanged({ textColor: '#ff0000' }, { textColor: 'red' })).toBe(
      false
    );
    expect(
      styleChanged({ textColor: 'rgb(255, 0, 0)' }, { textColor: '#F00' })
    ).toBe(false);
  });

  it('is false for a platform color created again', () => {
    expect(
      styleChanged(
        { textColor: PlatformColor('labelColor') },
        { textColor: PlatformColor('labelColor') }
      )
    ).toBe(false);
  });

  it('is true for a different platform color', () => {
    expect(
      styleChanged(
        { textColor: PlatformColor('labelColor') },
        { textColor: PlatformColor('systemRedColor') }
      )
    ).toBe(true);
  });

  it('is false for a dynamic color created again', () => {
    const make = () => DynamicColorIOS({ light: '#000000', dark: '#ffffff' });
    expect(styleChanged({ textColor: make() }, { textColor: make() })).toBe(
      false
    );
  });

  it('is true for a dynamic color with a different variant', () => {
    expect(
      styleChanged(
        { textColor: DynamicColorIOS({ light: '#000000', dark: '#ffffff' }) },
        { textColor: DynamicColorIOS({ light: '#000000', dark: '#eeeeee' }) }
      )
    ).toBe(true);
  });

  it('is true when a color is added or removed', () => {
    expect(styleChanged({}, { textColor: 'red' })).toBe(true);
    expect(styleChanged({ textColor: 'red' }, {})).toBe(true);
  });
});
