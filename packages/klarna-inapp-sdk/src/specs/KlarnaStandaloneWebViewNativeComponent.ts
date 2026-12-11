import type { ViewProps } from 'react-native/Libraries/Components/View/ViewPropTypes';
import type { HostComponent } from 'react-native';
import codegenNativeComponent from 'react-native/Libraries/Utilities/codegenNativeComponent';
import codegenNativeCommands from 'react-native/Libraries/Utilities/codegenNativeCommands';
import type { DirectEventHandler } from 'react-native/Libraries/Types/CodegenTypes';
import React from 'react';
import type { Double, Int32 } from 'react-native/Libraries/Types/CodegenTypes';

export interface RNKlarnaStandaloneWebViewProps extends ViewProps {
  returnUrl: string;
  theme: string;
  onLoadStart: DirectEventHandler<KlarnaWebViewNavigationEvent>;
  onLoadEnd: DirectEventHandler<KlarnaWebViewNavigationEvent>;
  onError: DirectEventHandler<KlarnaWebViewError>;
  onLoadProgress: DirectEventHandler<KlarnaWebViewProgressEvent>;
  onKlarnaMessage: DirectEventHandler<KlarnaWebViewKlarnaMessageEvent>;
  onSetCookiesResult: DirectEventHandler<KlarnaWebViewSetCookiesResultEvent>;

  /* Android only */
  onRenderProcessGone: DirectEventHandler<KlarnaWebViewRenderProcessGoneEvent>;
  overScrollMode: string;
  /* End of Android only */

  /* iOS only */
  bounces: boolean;
  sharedCookiesEnabled: boolean;
  onContentProcessDidTerminate: DirectEventHandler<KlarnaWebViewContentProcessDidTerminateEvent>;
  /* End of iOS only */
}

type KlarnaWebViewNavigationEvent = Readonly<{
  navigationEvent: Readonly<{
    url: string;
    loading: boolean;
    title: string;
    canGoBack: boolean;
    canGoForward: boolean;
  }>;
}>;

type KlarnaWebViewError = Readonly<{
  error: Readonly<{
    url: string;
    loading: boolean;
    title: string;
    canGoBack: boolean;
    canGoForward: boolean;
    code: Int32;
    description: string;
  }>;
}>;

type KlarnaWebViewProgressEvent = Readonly<{
  progressEvent: Readonly<{
    url: string;
    loading: boolean;
    title: string;
    canGoBack: boolean;
    canGoForward: boolean;
    progress: Double;
  }>;
}>;

type KlarnaWebViewKlarnaMessageEvent = Readonly<{
  klarnaMessageEvent: Readonly<{
    action: string;
    params: string;
    // TODO What is a KlarnaWebViewComponent?
    // component: KlarnaWebViewComponent;
  }>;
}>;

type KlarnaWebViewSetCookiesResultEvent = Readonly<{
  setCookiesResult: Readonly<{
    requestId: Int32;
    // Empty when every cookie was stored.
    error: string;
  }>;
}>;

type KlarnaWebViewRenderProcessGoneEvent = Readonly<{
  renderProcessGoneEvent: Readonly<{
    didCrash: boolean;
  }>;
}>;

type KlarnaWebViewContentProcessDidTerminateEvent = Readonly<{
  contentProcessDidTerminateEvent: Readonly<{
    url: string;
    loading: boolean;
    title: string;
    canGoBack: boolean;
    canGoForward: boolean;
  }>;
}>;

type KlarnaStandaloneWebViewNativeComponentType =
  HostComponent<RNKlarnaStandaloneWebViewProps>;

interface RNKlarnaStandaloneWebViewNativeCommands {
  load: (
    viewRef: React.ElementRef<KlarnaStandaloneWebViewNativeComponentType>,
    url: string,
    optionsJson: string
  ) => void;
  goBack: (
    viewRef: React.ElementRef<KlarnaStandaloneWebViewNativeComponentType>
  ) => void;
  goForward: (
    viewRef: React.ElementRef<KlarnaStandaloneWebViewNativeComponentType>
  ) => void;
  reload: (
    viewRef: React.ElementRef<KlarnaStandaloneWebViewNativeComponentType>
  ) => void;
  stopLoading: (
    viewRef: React.ElementRef<KlarnaStandaloneWebViewNativeComponentType>
  ) => void;
  setCookies: (
    viewRef: React.ElementRef<KlarnaStandaloneWebViewNativeComponentType>,
    requestId: Int32,
    cookiesJson: string
  ) => void;
}

export const Commands: RNKlarnaStandaloneWebViewNativeCommands =
  codegenNativeCommands<RNKlarnaStandaloneWebViewNativeCommands>({
    supportedCommands: [
      'load',
      'goBack',
      'goForward',
      'reload',
      'stopLoading',
      'setCookies',
    ],
  });

export default codegenNativeComponent<RNKlarnaStandaloneWebViewProps>(
  'RNKlarnaStandaloneWebView'
) as KlarnaStandaloneWebViewNativeComponentType;
