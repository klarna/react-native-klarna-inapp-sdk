import {
  KlarnaPaymentView,
  type KlarnaPaymentViewProps,
} from '../KlarnaPaymentView';
import { Commands } from '../specs/KlarnaPaymentViewNativeComponent';

jest.mock('../specs/KlarnaPaymentViewNativeComponent', () => ({
  __esModule: true,
  default: 'RNKlarnaPaymentView',
  Commands: {
    initialize: jest.fn(),
    load: jest.fn(),
    loadPaymentReview: jest.fn(),
    authorize: jest.fn(),
    reauthorize: jest.fn(),
    finalize: jest.fn(),
  },
}));

const error = {
  action: 'load',
  isFatal: false,
  message: 'failed',
  name: 'LoadError',
  sessionId: 'session-id',
};

function setUp(
  propOverrides: Partial<KlarnaPaymentViewProps> = {},
  { mounted = true }: { mounted?: boolean } = {}
) {
  const props: KlarnaPaymentViewProps = {
    style: {},
    category: 'klarna',
    returnUrl: 'returnUrl://',
    onInitialized: jest.fn(),
    onLoaded: jest.fn(),
    onLoadedPaymentReview: jest.fn(),
    onAuthorized: jest.fn(
      (
        _approved: boolean,
        _authToken: string | null,
        _finalize: boolean | null
      ) => {}
    ),
    onReauthorized: jest.fn(),
    onFinalized: jest.fn(),
    onError: jest.fn(),
    ...propOverrides,
  };
  const view = new KlarnaPaymentView(props);
  // The view isn't mounted, so apply state updates by hand.
  view.setState = jest.fn((state: any) => {
    view.state = { ...view.state, ...state };
  });
  // Stands in for the mounted native view that the commands are sent to.
  const nativeView = mounted ? {} : null;
  (view.paymentViewRef as { current: unknown }).current = nativeView;

  const nativeProps = (view.render() as any).props;

  return { ...props, view, nativeView, nativeProps };
}

beforeEach(() => {
  jest.clearAllMocks();
  // The view logs every resize.
  jest.spyOn(console, 'log').mockImplementation(() => {});
});

describe('KlarnaPaymentView', () => {
  describe('props', () => {
    it('passes the category through', () => {
      const { nativeProps } = setUp({ category: 'pay_later' });

      expect(nativeProps.category).toBe('pay_later');
    });

    it('sends an empty category when none is given', () => {
      const { nativeProps } = setUp({ category: undefined });

      expect(nativeProps.category).toBe('');
    });

    it('passes the return URL through', () => {
      const { nativeProps } = setUp();

      expect(nativeProps.returnUrl).toBe('returnUrl://');
    });

    it('sends an empty return URL when none is given', () => {
      const { nativeProps } = setUp({ returnUrl: undefined as any });

      expect(nativeProps.returnUrl).toBe('');
    });

    it('starts with a height of zero', () => {
      const { nativeProps } = setUp();

      expect(nativeProps.style.height).toBe(0);
    });
  });

  describe('events', () => {
    it('forwards onInitialized, onLoaded and onLoadedPaymentReview', () => {
      const props = setUp();

      props.nativeProps.onInitialized({ nativeEvent: {} });
      props.nativeProps.onLoaded({ nativeEvent: {} });
      props.nativeProps.onLoadedPaymentReview({ nativeEvent: {} });

      expect(props.onInitialized).toHaveBeenCalledWith();
      expect(props.onLoaded).toHaveBeenCalledWith();
      expect(props.onLoadedPaymentReview).toHaveBeenCalledWith();
    });

    it('forwards onAuthorized', () => {
      const props = setUp();

      props.nativeProps.onAuthorized({
        nativeEvent: {
          approved: true,
          authToken: 'token',
          finalizeRequired: false,
        },
      });

      expect(props.onAuthorized).toHaveBeenCalledWith(true, 'token', false);
    });

    it('turns an empty auth token into null', () => {
      const props = setUp();

      props.nativeProps.onAuthorized({
        nativeEvent: {
          approved: false,
          authToken: '',
          finalizeRequired: false,
        },
      });
      props.nativeProps.onReauthorized({
        nativeEvent: { approved: false, authToken: '' },
      });
      props.nativeProps.onFinalized({
        nativeEvent: { approved: false, authToken: '' },
      });

      expect(props.onAuthorized).toHaveBeenCalledWith(false, null, false);
      expect(props.onReauthorized).toHaveBeenCalledWith(false, null);
      expect(props.onFinalized).toHaveBeenCalledWith(false, null);
    });

    it('forwards onReauthorized and onFinalized', () => {
      const props = setUp();

      props.nativeProps.onReauthorized({
        nativeEvent: { approved: true, authToken: 'token' },
      });
      props.nativeProps.onFinalized({
        nativeEvent: { approved: true, authToken: 'token' },
      });

      expect(props.onReauthorized).toHaveBeenCalledWith(true, 'token');
      expect(props.onFinalized).toHaveBeenCalledWith(true, 'token');
    });

    it('forwards onError', () => {
      const props = setUp();

      props.nativeProps.onError({ nativeEvent: { error } });

      expect(props.onError).toHaveBeenCalledWith(error);
    });

    it('passes the whole event to callbacks that take one argument', () => {
      const oldProps = {
        style: {},
        category: 'klarna',
        onInitialized: jest.fn((_event: any) => {}),
        onLoaded: jest.fn((_event: any) => {}),
        onLoadedPaymentReview: jest.fn((_event: any) => {}),
        onAuthorized: jest.fn((_event: any) => {}),
        onReauthorized: jest.fn((_event: any) => {}),
        onFinalized: jest.fn((_event: any) => {}),
        onError: jest.fn((_event: any) => {}),
      };
      const nativeProps = (new KlarnaPaymentView(oldProps).render() as any)
        .props;
      const event = { nativeEvent: { approved: true, authToken: 'token' } };

      nativeProps.onInitialized(event);
      nativeProps.onLoaded(event);
      nativeProps.onLoadedPaymentReview(event);
      nativeProps.onAuthorized(event);
      nativeProps.onReauthorized(event);
      nativeProps.onFinalized(event);
      nativeProps.onError(event);

      expect(oldProps.onInitialized).toHaveBeenCalledWith(event);
      expect(oldProps.onLoaded).toHaveBeenCalledWith(event);
      expect(oldProps.onLoadedPaymentReview).toHaveBeenCalledWith(event);
      expect(oldProps.onAuthorized).toHaveBeenCalledWith(event);
      expect(oldProps.onReauthorized).toHaveBeenCalledWith(event);
      expect(oldProps.onFinalized).toHaveBeenCalledWith(event);
      expect(oldProps.onError).toHaveBeenCalledWith(event);
    });

    it('ignores events without a callback', () => {
      const { nativeProps } = setUp({
        onInitialized: undefined as any,
        onLoaded: undefined as any,
        onLoadedPaymentReview: undefined as any,
        onAuthorized: undefined as any,
        onReauthorized: undefined as any,
        onFinalized: undefined as any,
        onError: undefined as any,
      });
      const event = { nativeEvent: { approved: true, authToken: '', error } };

      expect(() => {
        nativeProps.onInitialized(event);
        nativeProps.onLoaded(event);
        nativeProps.onLoadedPaymentReview(event);
        nativeProps.onAuthorized(event);
        nativeProps.onReauthorized(event);
        nativeProps.onFinalized(event);
        nativeProps.onError(event);
      }).not.toThrow();
    });

    it('resizes the native view to the height from onResized', () => {
      const { view, nativeProps } = setUp();

      nativeProps.onResized({ nativeEvent: { height: '120.5' } });

      expect((view.render() as any).props.style.height).toBe(120.5);
    });

    it('does not update the state when the height is unchanged', () => {
      const { view, nativeProps } = setUp();

      nativeProps.onResized({ nativeEvent: { height: '120' } });
      nativeProps.onResized({ nativeEvent: { height: '120' } });

      expect(view.setState).toHaveBeenCalledTimes(1);
    });
  });

  describe('commands', () => {
    it('sends initialize with the client token and return URL', () => {
      const { view, nativeView } = setUp();

      view.initialize('client-token', 'returnUrl://');

      expect(Commands.initialize).toHaveBeenCalledWith(
        nativeView,
        'client-token',
        'returnUrl://'
      );
    });

    it('sends initialize with an empty return URL by default', () => {
      const { view, nativeView } = setUp();

      view.initialize('client-token');

      expect(Commands.initialize).toHaveBeenCalledWith(
        nativeView,
        'client-token',
        ''
      );
    });

    it('sends load, reauthorize and finalize with the session data', () => {
      const { view, nativeView } = setUp();

      view.load('data');
      view.reauthorize('data');
      view.finalize('data');

      expect(Commands.load).toHaveBeenCalledWith(nativeView, 'data');
      expect(Commands.reauthorize).toHaveBeenCalledWith(nativeView, 'data');
      expect(Commands.finalize).toHaveBeenCalledWith(nativeView, 'data');
    });

    it('sends empty session data by default', () => {
      const { view, nativeView } = setUp();

      view.load();
      view.reauthorize();
      view.finalize();
      view.authorize();

      expect(Commands.load).toHaveBeenCalledWith(nativeView, '');
      expect(Commands.reauthorize).toHaveBeenCalledWith(nativeView, '');
      expect(Commands.finalize).toHaveBeenCalledWith(nativeView, '');
      expect(Commands.authorize).toHaveBeenCalledWith(nativeView, true, '');
    });

    it('sends authorize with the session data', () => {
      const { view, nativeView } = setUp();

      view.authorize(true, 'data');

      expect(Commands.authorize).toHaveBeenCalledWith(nativeView, true, 'data');
    });

    it('sends loadPaymentReview', () => {
      const { view, nativeView } = setUp();

      view.loadPaymentReview();

      expect(Commands.loadPaymentReview).toHaveBeenCalledWith(nativeView);
    });

    it('sends no command before the native view is mounted', () => {
      const { view } = setUp({}, { mounted: false });

      view.initialize('client-token');
      view.load();
      view.loadPaymentReview();
      view.authorize();
      view.reauthorize();
      view.finalize();

      Object.values(Commands).forEach((command) =>
        expect(command).not.toHaveBeenCalled()
      );
    });
  });
});
