import { KlarnaPaymentView } from '../KlarnaPaymentView';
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

function setUp() {
  const view = new KlarnaPaymentView({ style: {}, category: 'klarna' });
  // Stands in for the mounted native view that the commands are sent to.
  const nativeView = {};
  (view.paymentViewRef as { current: unknown }).current = nativeView;
  return { view, nativeView };
}

describe('KlarnaPaymentView.authorize', () => {
  beforeEach(() => {
    jest.clearAllMocks();
  });

  it('auto-finalizes by default', () => {
    const { view, nativeView } = setUp();
    view.authorize();
    expect(Commands.authorize).toHaveBeenCalledWith(nativeView, true, '');
  });

  it('passes autoFinalize false to the native view', () => {
    const { view, nativeView } = setUp();
    view.authorize(false, '{"order":1}');
    expect(Commands.authorize).toHaveBeenCalledWith(
      nativeView,
      false,
      '{"order":1}'
    );
  });

  it('treats a null autoFinalize as the default', () => {
    const { view, nativeView } = setUp();
    view.authorize(null);
    expect(Commands.authorize).toHaveBeenCalledWith(nativeView, true, '');
  });
});
