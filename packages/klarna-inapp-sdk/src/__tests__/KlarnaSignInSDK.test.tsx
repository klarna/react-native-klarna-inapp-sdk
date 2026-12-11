import { KlarnaSignInSDK } from '../KlarnaSignInSDK';
import type { KlarnaSignInOptions } from '../KlarnaSignInSDK';
import RNKlarnaSignIn from '../specs/NativeKlarnaSignIn';

jest.mock('../specs/NativeKlarnaSignIn', () => ({
  __esModule: true,
  default: {
    init: jest.fn().mockResolvedValue(undefined),
    dispose: jest.fn().mockResolvedValue(undefined),
    signIn: jest.fn().mockResolvedValue({ action: 'KlarnaSignInToken' }),
  },
}));

async function createSdk() {
  return KlarnaSignInSDK.createInstance({
    environment: 'playground',
    region: 'eu',
    returnUrl: 'my-app://return',
  } as never);
}

const baseOptions = {
  clientId: 'client',
  scope: 'openid',
  market: 'SE',
  locale: 'en-SE',
};

describe('KlarnaSignInSDK.signIn with options', () => {
  beforeEach(() => jest.clearAllMocks());

  it('passes the trimmed redirectUrl to the native module', async () => {
    const sdk = await createSdk();
    await sdk.signIn({
      ...baseOptions,
      redirectUrl: ' my-app://redirect ',
      tokenizationId: 'tok',
    });
    expect(RNKlarnaSignIn.signIn).toHaveBeenCalledWith(
      sdk.instanceId,
      'client',
      'openid',
      'SE',
      'en-SE',
      'my-app://redirect',
      'tok'
    );
  });

  it('accepts an https redirectUrl', async () => {
    const sdk = await createSdk();
    await sdk.signIn({
      ...baseOptions,
      redirectUrl: 'https://example.com/signin',
    });
    expect(RNKlarnaSignIn.signIn).toHaveBeenCalledWith(
      sdk.instanceId,
      'client',
      'openid',
      'SE',
      'en-SE',
      'https://example.com/signin',
      undefined
    );
  });

  it('does not log a deprecation warning', async () => {
    const warn = jest.spyOn(console, 'warn').mockImplementation(() => {});
    const sdk = await createSdk();
    await sdk.signIn({ ...baseOptions, redirectUrl: 'my-app://redirect' });
    expect(warn).not.toHaveBeenCalled();
    warn.mockRestore();
  });

  it('rejects a blank redirectUrl without calling the native module', async () => {
    const sdk = await createSdk();
    await expect(
      sdk.signIn({ ...baseOptions, redirectUrl: '   ' })
    ).rejects.toEqual({
      isFatal: false,
      message: 'Invalid or null redirect URL',
      name: 'KlarnaSignInMissingRedirectUrl',
    });
    expect(RNKlarnaSignIn.signIn).not.toHaveBeenCalled();
  });

  it('rejects a missing redirectUrl without throwing synchronously', async () => {
    const sdk = await createSdk();
    const options = { ...baseOptions } as unknown as KlarnaSignInOptions;
    let result: Promise<unknown> | undefined;
    expect(() => {
      result = sdk.signIn(options);
    }).not.toThrow();
    await expect(result).rejects.toMatchObject({
      isFatal: false,
      name: 'KlarnaSignInMissingRedirectUrl',
    });
    expect(RNKlarnaSignIn.signIn).not.toHaveBeenCalled();
  });

  it('rejects a null redirectUrl', async () => {
    const sdk = await createSdk();
    await expect(
      sdk.signIn({
        ...baseOptions,
        redirectUrl: null,
      } as unknown as KlarnaSignInOptions)
    ).rejects.toMatchObject({
      isFatal: false,
      name: 'KlarnaSignInMissingRedirectUrl',
    });
    expect(RNKlarnaSignIn.signIn).not.toHaveBeenCalled();
  });

  it.each(['tok-123', 'example.com/signin', '1app://redirect', '://redirect'])(
    'rejects the redirectUrl %p, which has no URL scheme',
    async (redirectUrl) => {
      const sdk = await createSdk();
      await expect(sdk.signIn({ ...baseOptions, redirectUrl })).rejects.toEqual(
        {
          isFatal: false,
          message: 'Invalid redirect URL: it has no URL scheme',
          name: 'KlarnaSignInInvalidRedirectUrl',
        }
      );
      expect(RNKlarnaSignIn.signIn).not.toHaveBeenCalled();
    }
  );

  it('does not throw synchronously when scope is missing at runtime', async () => {
    (RNKlarnaSignIn.signIn as jest.Mock).mockRejectedValueOnce({
      userInfo: {
        isFatal: true,
        message: 'Scopes are invalid or nil.',
        name: 'KlarnaSignInInvalidScope',
      },
    });
    const sdk = await createSdk();
    const options = {
      clientId: 'client',
      market: 'SE',
      locale: 'en-SE',
      redirectUrl: 'my-app://redirect',
    } as unknown as KlarnaSignInOptions;
    let result: Promise<unknown> | undefined;
    expect(() => {
      result = sdk.signIn(options);
    }).not.toThrow();
    await expect(result).rejects.toMatchObject({
      isFatal: true,
      name: 'KlarnaSignInInvalidScope',
    });
  });

  it('still rejects a tokenization scope without a tokenizationId', async () => {
    const sdk = await createSdk();
    await expect(
      sdk.signIn({
        ...baseOptions,
        scope: 'openid payment:customer_present',
        redirectUrl: 'my-app://redirect',
      })
    ).rejects.toMatchObject({
      isFatal: false,
      name: 'KlarnaSignInMissingTokenizationId',
    });
    expect(RNKlarnaSignIn.signIn).not.toHaveBeenCalled();
  });
});

describe('KlarnaSignInSDK.signIn with positional arguments (deprecated)', () => {
  beforeEach(() => jest.clearAllMocks());

  it('sends a null redirectUrl to the native module', async () => {
    const warn = jest.spyOn(console, 'warn').mockImplementation(() => {});
    const sdk = await createSdk();
    await sdk.signIn('client', 'openid', 'SE', 'en-SE', 'tok');
    expect(RNKlarnaSignIn.signIn).toHaveBeenCalledWith(
      sdk.instanceId,
      'client',
      'openid',
      'SE',
      'en-SE',
      null,
      'tok'
    );
    warn.mockRestore();
  });

  it('works without a tokenizationId', async () => {
    const warn = jest.spyOn(console, 'warn').mockImplementation(() => {});
    const sdk = await createSdk();
    await sdk.signIn('client', 'openid', 'SE', 'en-SE');
    expect(RNKlarnaSignIn.signIn).toHaveBeenCalledWith(
      sdk.instanceId,
      'client',
      'openid',
      'SE',
      'en-SE',
      null,
      undefined
    );
    warn.mockRestore();
  });

  it('logs a deprecation warning in development', async () => {
    const warn = jest.spyOn(console, 'warn').mockImplementation(() => {});
    const sdk = await createSdk();
    await sdk.signIn('client', 'openid', 'SE', 'en-SE');
    expect(warn).toHaveBeenCalledWith(expect.stringContaining('deprecated'));
    warn.mockRestore();
  });

  it('still rejects a tokenization scope without a tokenizationId', async () => {
    const warn = jest.spyOn(console, 'warn').mockImplementation(() => {});
    const sdk = await createSdk();
    await expect(
      sdk.signIn('client', 'payment:customer_not_present', 'SE', 'en-SE')
    ).rejects.toMatchObject({ name: 'KlarnaSignInMissingTokenizationId' });
    expect(RNKlarnaSignIn.signIn).not.toHaveBeenCalled();
    warn.mockRestore();
  });
});
