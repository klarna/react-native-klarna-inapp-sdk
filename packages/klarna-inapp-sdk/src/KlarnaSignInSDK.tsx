import RNKlarnaSignIn from './specs/NativeKlarnaSignIn';
import type { KlarnaEnvironment } from './types/common/KlarnaEnvironment';
import type { KlarnaMobileSDKError } from './types/common/KlarnaMobileSDKError';
import type { KlarnaProductEvent } from './types/common/KlarnaProductEvent';
import type { KlarnaRegion } from './types/common/KlarnaRegion';
import { rejectWith } from './utils/errors';
import { hasUrlScheme } from './utils/url';

export interface KlarnaSignInProps {
  /** The environment the sign-in runs in. */
  readonly environment: KlarnaEnvironment;
  /** The regional endpoint requests are made to. */
  readonly region: KlarnaRegion;
  /**
   * The URL that brings the user back to your app, e.g. from an eID app such as BankID.
   *
   * On iOS it must be registered in your app, e.g. a custom URL scheme in the `CFBundleURLTypes` of your
   * Info.plist. It must not be the `redirectUrl` passed to `signIn`, nor overlap it, and must use a different
   * scheme when the `redirectUrl` is a custom scheme. When your app's URL handler receives it, treat it as a
   * plain resume to your app — do not navigate, reset your UI, or treat a code-less hit as a completed sign-in.
   *
   * On Android the sign-in does not use it: eID apps reopen your app through the SDK's own return URL.
   * It is still required when creating the instance.
   */
  readonly returnUrl: string;
}

/** The parameters of `KlarnaSignInSDK.signIn`. */
export interface KlarnaSignInOptions {
  /** The UUID you get when creating your Klarna OAuth 2.0 app. */
  readonly clientId: string;
  /** Space-separated list of scopes to request from the user. */
  readonly scope: string;
  /** The market or the country where this integration is available. */
  readonly market: string;
  /** The language to present to the user. */
  readonly locale: string;
  /**
   * The URL that completes the sign-in: Klarna sends the user back to it with the sign-in result (the OAuth
   * `redirect_uri`). It must have a URL scheme, e.g. `my-app://signin` or `https://example.com/signin`.
   *
   * On iOS 17.4+ an `https` Universal Link on a domain declared in your app's Associated Domains with the
   * `webcredentials:` service (and a matching `apple-app-site-association` file on the domain) is recommended.
   * A custom URL scheme is supported, and is required below iOS 17.4.
   * `returnUrl` must differ from it, without overlapping it, and use a different scheme if this URL is a custom
   * scheme. An invalid combination fails the sign-in with a fatal `KlarnaSignInInvalidAppReturnUrl` error.
   *
   * On Android it is either an `https` App Link handled by `KlarnaRedirectReceiverActivity`, which requires
   * `android:autoVerify="true"` on its intent-filter and a matching `assetlinks.json` on the domain, or a
   * custom scheme URL.
   */
  readonly redirectUrl: string;
  /**
   * The id to enable tokenization. Required when `scope` includes `payment:customer_not_present` or
   * `payment:customer_present`.
   */
  readonly tokenizationId?: string;
}

// declare a class that receive the KlarnaSignInProps in the initializer and expose a method to sign in
export class KlarnaSignInSDK {
  readonly environment: KlarnaEnvironment;
  readonly region: KlarnaRegion;
  readonly returnUrl: string;
  readonly instanceId: string;

  private constructor(props: KlarnaSignInProps, instanceId: string) {
    this.environment = props.environment;
    this.region = props.region;
    this.returnUrl = props.returnUrl;
    this.instanceId = instanceId;
  }

  /**
   * Creates a Klarna sign-in instance. Call `dispose()` on it when it is no longer needed.
   *
   * @param props The environment, region and `returnUrl` of the instance, see `KlarnaSignInProps`.
   * @returns A promise resolving to the instance, or rejecting with a `KlarnaMobileSDKError`, e.g.
   * `KlarnaSignInMissingReturnUrl` when `returnUrl` is blank.
   */
  static async createInstance(
    props: KlarnaSignInProps
  ): Promise<KlarnaSignInSDK> {
    if (props.returnUrl.trim() === '') {
      return new Promise((_, reject) => {
        const sdkError: KlarnaMobileSDKError = {
          isFatal: true,
          message: 'Invalid or null return URL',
          name: 'KlarnaSignInMissingReturnUrl',
        };
        reject(sdkError);
      });
    }
    return new Promise((resolve, reject) => {
      let instanceId = Math.random().toString(36).substring(2, 15);
      RNKlarnaSignIn.init(
        instanceId,
        props.environment,
        props.region,
        props.returnUrl
      )
        .then((_) => {
          resolve(new KlarnaSignInSDK(props, instanceId));
        })
        .catch((error) => {
          const errorInfo = error.userInfo;
          const sdkError: KlarnaMobileSDKError = {
            isFatal: errorInfo.isFatal,
            message: errorInfo.message,
            name: errorInfo.name,
            sessionId: errorInfo.sessionId,
            params: errorInfo.params,
          };
          reject(sdkError);
        });
    });
  }

  dispose(): Promise<void> {
    return RNKlarnaSignIn.dispose(this.instanceId);
  }

  /**
   * Signs in the user with Klarna.
   *
   * @deprecated Pass a `KlarnaSignInOptions` object with a `redirectUrl` instead:
   * `signIn({ clientId, scope, market, locale, redirectUrl, tokenizationId })`. This positional form sends no
   * `redirectUrl`, so the sign-in completes on the `returnUrl` given when creating the instance. It will be
   * removed in 3.0.
   *
   * @param clientId The UUID you get when creating your Klarna OAuth 2.0 app.
   * @param scope Space-separated list of scopes to request from the user.
   * @param market The market or the country where this integration is available.
   * @param locale The language to present to the user.
   * @param tokenizationId The id to enable tokenization. Required when `scope` includes
   * `payment:customer_not_present` or `payment:customer_present`.
   * @returns A promise resolving to the sign-in event, `KlarnaSignInToken` carrying the token on success.
   * It rejects with a `KlarnaMobileSDKError`.
   */
  signIn(
    clientId: string,
    scope: string,
    market: string,
    locale: string,
    tokenizationId?: string
  ): Promise<KlarnaProductEvent>;
  /**
   * Signs in the user with Klarna.
   *
   * The sign-in completes on `options.redirectUrl`. The `returnUrl` given when creating the instance is only
   * used to bring the user back to your app, e.g. from an eID app such as BankID, and on Android not even for
   * that.
   *
   * @param options The sign-in parameters, see `KlarnaSignInOptions`.
   * @returns A promise resolving to the sign-in event, `KlarnaSignInToken` carrying the token on success.
   * It rejects with a `KlarnaMobileSDKError`, e.g. `KlarnaSignInMissingRedirectUrl` when `redirectUrl` is
   * missing or blank, or `KlarnaSignInInvalidRedirectUrl` when it has no URL scheme.
   */
  // TypeScript overloads, which the base ESLint rule reports as duplicates.
  // eslint-disable-next-line no-dupe-class-members
  signIn(options: KlarnaSignInOptions): Promise<KlarnaProductEvent>;
  // eslint-disable-next-line no-dupe-class-members
  signIn(
    clientIdOrOptions: string | KlarnaSignInOptions,
    scope?: string,
    market?: string,
    locale?: string,
    tokenizationId?: string
  ): Promise<KlarnaProductEvent> {
    if (typeof clientIdOrOptions === 'object' && clientIdOrOptions !== null) {
      const options = clientIdOrOptions;
      const redirectUrl: unknown = options.redirectUrl;
      if (typeof redirectUrl !== 'string' || redirectUrl.trim() === '') {
        return rejectWith({
          isFatal: false,
          message: 'Invalid or null redirect URL',
          name: 'KlarnaSignInMissingRedirectUrl',
        });
      }
      const trimmedRedirectUrl = redirectUrl.trim();
      if (!hasUrlScheme(trimmedRedirectUrl)) {
        return rejectWith({
          isFatal: false,
          message: 'Invalid redirect URL: it has no URL scheme',
          name: 'KlarnaSignInInvalidRedirectUrl',
        });
      }
      return this.performSignIn(
        options.clientId,
        options.scope,
        options.market,
        options.locale,
        trimmedRedirectUrl,
        options.tokenizationId
      );
    }
    if (__DEV__) {
      console.warn(
        'KlarnaSignInSDK.signIn(clientId, scope, market, locale, tokenizationId) is deprecated and will be ' +
          'removed in 3.0. Call signIn({ clientId, scope, market, locale, redirectUrl, tokenizationId }) instead.'
      );
    }
    return this.performSignIn(
      clientIdOrOptions,
      scope as string,
      market as string,
      locale as string,
      null,
      tokenizationId
    );
  }

  private performSignIn(
    clientId: string,
    scope: string,
    market: string,
    locale: string,
    redirectUrl: string | null,
    tokenizationId?: string
  ): Promise<KlarnaProductEvent> {
    const scopes = typeof scope === 'string' ? scope.split(' ') : [];
    const tokenizationScopes = [
      'payment:customer_not_present',
      'payment:customer_present',
    ];
    const isTokenizationScopeIncluded = tokenizationScopes.some((value) =>
      scopes.includes(value)
    );
    if (
      isTokenizationScopeIncluded &&
      (!tokenizationId || tokenizationId.trim() === '')
    ) {
      return rejectWith({
        isFatal: false,
        message: `Found ${tokenizationScopes} in scope but tokenizationId is empty.`,
        name: 'KlarnaSignInMissingTokenizationId',
      });
    }
    return new Promise((resolve, reject) => {
      RNKlarnaSignIn.signIn(
        this.instanceId,
        clientId,
        scope,
        market,
        locale,
        redirectUrl,
        tokenizationId
      )
        .then((result) => {
          resolve(result);
        })
        .catch((error) => {
          const errorInfo = error.userInfo;
          const sdkError: KlarnaMobileSDKError = {
            isFatal: errorInfo.isFatal,
            message: errorInfo.message,
            name: errorInfo.name,
            sessionId: errorInfo.sessionId,
            params: errorInfo.params,
          };
          reject(sdkError);
        });
    });
  }
}
