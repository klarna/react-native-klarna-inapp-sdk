import {
  KlarnaExpressCheckoutView,
  type KlarnaExpressCheckoutAuthorizationResponse,
  type KlarnaExpressCheckoutViewProps,
} from '../KlarnaExpressCheckoutView';
import { KlarnaEnvironment } from '../types/common/KlarnaEnvironment';
import { KlarnaRegion } from '../types/common/KlarnaRegion';
import { KlarnaButtonTheme } from '../types/button/KlarnaButtonTheme';
import { KlarnaButtonShape } from '../types/button/KlarnaButtonShape';
import { KlarnaButtonStyle } from '../types/button/KlarnaButtonStyle';

jest.mock('../specs/KlarnaExpressCheckoutViewNativeComponent', () => ({
  __esModule: true,
  default: 'RNKlarnaExpressCheckoutView',
}));

const authorizationResponse: KlarnaExpressCheckoutAuthorizationResponse = {
  showForm: true,
  approved: true,
  finalizedRequired: false,
  clientToken: 'client-token',
  authorizationToken: 'authorization-token',
  sessionId: 'session-id',
  collectedShippingAddress: '',
  merchantReference1: 'reference-1',
  merchantReference2: '',
  paymentMethodCategories: ['pay_now', 'pay_later'],
};

function setUp(propOverrides: Partial<KlarnaExpressCheckoutViewProps> = {}) {
  const props: KlarnaExpressCheckoutViewProps = {
    sessionOptions: { clientId: 'client-id' },
    locale: 'en-US',
    environment: KlarnaEnvironment.Playground,
    region: KlarnaRegion.NA,
    returnUrl: 'returnUrl://',
    onAuthorized: jest.fn(),
    onError: jest.fn(),
    ...propOverrides,
  };
  const view = new KlarnaExpressCheckoutView(props);
  // The view isn't mounted, so apply state updates by hand.
  view.setState = jest.fn((state: any) => {
    view.state = { ...view.state, ...state };
  });
  const nativeProps = () => (view.render() as any).props;

  return { ...props, view, nativeProps };
}

describe('KlarnaExpressCheckoutView', () => {
  describe('session', () => {
    it('sends a client-side session with its client ID', () => {
      const { nativeProps } = setUp({
        sessionOptions: { clientId: 'client-id' },
      });

      expect(nativeProps().sessionType).toBe('clientId');
      expect(nativeProps().clientId).toBe('client-id');
      expect(nativeProps().clientToken).toBe('');
    });

    it('sends a server-side session with its client token', () => {
      const { nativeProps } = setUp({
        sessionOptions: { clientToken: 'client-token' },
      });

      expect(nativeProps().sessionType).toBe('clientToken');
      expect(nativeProps().clientId).toBe('');
      expect(nativeProps().clientToken).toBe('client-token');
    });
  });

  describe('props', () => {
    it('passes the required props through', () => {
      const { nativeProps } = setUp();

      expect(nativeProps().locale).toBe('en-US');
      expect(nativeProps().environment).toBe('playground');
      expect(nativeProps().region).toBe('na');
      expect(nativeProps().returnUrl).toBe('returnUrl://');
    });

    it('applies the defaults for the optional props', () => {
      const { nativeProps } = setUp();

      expect(nativeProps().theme).toBe('');
      expect(nativeProps().shape).toBe('');
      expect(nativeProps().buttonStyle).toBe('');
      expect(nativeProps().autoFinalize).toBe(true);
      expect(nativeProps().collectShippingAddress).toBe(false);
      expect(nativeProps().sessionData).toBe('');
    });

    it('passes the optional props through', () => {
      const { nativeProps } = setUp({
        theme: KlarnaButtonTheme.Dark,
        shape: KlarnaButtonShape.Pill,
        buttonStyle: KlarnaButtonStyle.Outlined,
        autoFinalize: false,
        collectShippingAddress: true,
        sessionData: '{"purchase_country":"US"}',
      });

      expect(nativeProps().theme).toBe('dark');
      expect(nativeProps().shape).toBe('pill');
      expect(nativeProps().buttonStyle).toBe('outlined');
      expect(nativeProps().autoFinalize).toBe(false);
      expect(nativeProps().collectShippingAddress).toBe(true);
      expect(nativeProps().sessionData).toBe('{"purchase_country":"US"}');
    });

    it('sends blank session data as empty', () => {
      const { nativeProps } = setUp({ sessionData: '  ' });

      expect(nativeProps().sessionData).toBe('');
    });
  });

  describe('size', () => {
    it('is full width and 48 high before the first resize', () => {
      const { nativeProps } = setUp();

      expect(nativeProps().style).toEqual({ width: '100%', height: 48 });
    });

    it('takes the height from onResized', () => {
      const { nativeProps } = setUp();

      nativeProps().onResized({ nativeEvent: { height: '56.5' } });

      expect(nativeProps().style.height).toBe(56.5);
    });

    it('goes back to 48 high when resized to zero', () => {
      const { nativeProps } = setUp();

      nativeProps().onResized({ nativeEvent: { height: '56' } });
      nativeProps().onResized({ nativeEvent: { height: '0' } });

      expect(nativeProps().style.height).toBe(48);
    });

    it('does not update the state when the height is unchanged', () => {
      const { view, nativeProps } = setUp();

      nativeProps().onResized({ nativeEvent: { height: '56' } });
      nativeProps().onResized({ nativeEvent: { height: '56' } });

      expect(view.setState).toHaveBeenCalledTimes(1);
    });

    it('applies the given style on top of the default size', () => {
      const { nativeProps } = setUp({ style: { height: 60, margin: 8 } });

      expect(nativeProps().style).toEqual({
        width: '100%',
        height: 60,
        margin: 8,
      });
    });
  });

  describe('events', () => {
    it('forwards the authorization response with its payment method categories', () => {
      const props = setUp();

      props
        .nativeProps()
        .onAuthorized({ nativeEvent: { authorizationResponse } });

      expect(props.onAuthorized).toHaveBeenCalledWith(authorizationResponse);
    });

    it('forwards the error', () => {
      const props = setUp();

      props.nativeProps().onError({
        nativeEvent: {
          error: { name: 'InvalidClientId', message: 'failed', isFatal: true },
        },
      });

      expect(props.onError).toHaveBeenCalledWith({
        name: 'InvalidClientId',
        message: 'failed',
        isFatal: true,
      });
    });

    it('ignores events without a callback', () => {
      const { nativeProps } = setUp({
        onAuthorized: undefined,
        onError: undefined,
      });

      expect(() => {
        nativeProps().onAuthorized({ nativeEvent: { authorizationResponse } });
        nativeProps().onError({
          nativeEvent: { error: { name: '', message: '', isFatal: false } },
        });
      }).not.toThrow();
    });
  });
});
