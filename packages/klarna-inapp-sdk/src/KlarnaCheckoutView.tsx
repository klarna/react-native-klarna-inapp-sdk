import React, { Component } from 'react';
import type { NativeSyntheticEvent, ViewStyle } from 'react-native';
import type { KlarnaProductEvent } from './types/common/KlarnaProductEvent';
import type { KlarnaMobileSDKError } from './types/common/KlarnaMobileSDKError';
import RNKlarnaCheckoutView, {
  Commands as RNKlarnaCheckoutViewCommands,
} from './specs/KlarnaCheckoutViewNativeComponent';

/**
 * @deprecated KCO has been migrated to Kustom Mobile SDK and is no longer supported in the react-native-klarna-inapp-sdk.
 */
export interface KlarnaCheckoutViewProps {
  style?: ViewStyle;
  readonly returnUrl: string;
  readonly onEvent?: (klarnaProductEvent: KlarnaProductEvent) => void;
  readonly onError?: (error: KlarnaMobileSDKError) => void;
}

interface KlarnaCheckoutViewState {
  nativeViewHeight: number;
}
/**
 * @deprecated KCO has been migrated to Kustom Mobile SDK and is no longer supported in the react-native-klarna-inapp-sdk.
 */
export class KlarnaCheckoutView extends Component<
  KlarnaCheckoutViewProps,
  KlarnaCheckoutViewState
> {
  checkoutViewRef = React.createRef() as React.RefObject<React.ElementRef<
    typeof RNKlarnaCheckoutView
  > | null>;
  private snippet: string | null = null;
  private isCheckoutViewReady = false;

  constructor(props: KlarnaCheckoutViewProps) {
    super(props);
    this.state = {
      nativeViewHeight: 0,
    };
    this.isCheckoutViewReady = false;
  }

  componentWillUnmount() {
    this.isCheckoutViewReady = false;
  }

  render() {
    return (
      <RNKlarnaCheckoutView
        ref={
          this.checkoutViewRef as React.Ref<
            React.ElementRef<typeof RNKlarnaCheckoutView>
          >
        }
        /* eslint-disable-next-line react-native/no-inline-styles */
        style={{
          width: '100%',
          height: this.state.nativeViewHeight,
          flexShrink: 1,
        }}
        returnUrl={this.props.returnUrl || ''}
        onEvent={(
          event: NativeSyntheticEvent<
            Readonly<{
              readonly productEvent: Readonly<{
                readonly action: string;
                readonly params: string;
              }>;
            }>
          >
        ) => {
          let params = {};
          try {
            params = JSON.parse(event.nativeEvent.productEvent.params);
          } catch (e) {
            console.error('Failed to parse productEvent.params', e);
          }
          const productEvent: KlarnaProductEvent = {
            action: event.nativeEvent.productEvent.action,
            params: params,
          };
          this.props.onEvent?.(productEvent);
        }}
        onError={(
          event: NativeSyntheticEvent<
            Readonly<{
              readonly error: Readonly<{
                readonly isFatal: boolean;
                readonly message: string;
                readonly name: string;
              }>;
            }>
          >
        ) => {
          const mobileSdkError: KlarnaMobileSDKError = {
            isFatal: event.nativeEvent.error.isFatal,
            message: event.nativeEvent.error.message,
            name: event.nativeEvent.error.name,
          };
          this.props.onError?.(mobileSdkError);
        }}
        onResized={(
          event: NativeSyntheticEvent<
            Readonly<{
              readonly height: string;
            }>
          >
        ) => {
          const newHeight = Number(event.nativeEvent.height);
          if (newHeight !== this.state.nativeViewHeight) {
            console.log(`onResized: new height is ${newHeight}`);
            this.setState({ nativeViewHeight: newHeight });
          }
        }}
        onCheckoutViewReady={() => {
          this.isCheckoutViewReady = true;
          console.log('Native checkout view is ready.');
          if (this.snippet) {
            console.log('Setting the snippet...');
            this.setSnippet(this.snippet);
            this.snippet = null;
          }
        }}
      />
    );
  }

  setSnippet = (snippet: string) => {
    this.snippet = snippet;
    const view = this.checkoutViewRef.current;
    if (view != null && this.isCheckoutViewReady) {
      RNKlarnaCheckoutViewCommands.setSnippet(view, snippet);
    } else {
      console.log(
        'setSnippet: checkout view is not ready yet. Will set snippet once ready.'
      );
    }
  };

  suspend = () => {
    const view = this.checkoutViewRef.current;
    if (view != null && this.isCheckoutViewReady) {
      RNKlarnaCheckoutViewCommands.suspend(view);
    } else {
      console.log('suspend: checkout view is not ready.');
    }
  };

  resume = () => {
    const view = this.checkoutViewRef.current;
    if (view != null && this.isCheckoutViewReady) {
      RNKlarnaCheckoutViewCommands.resume(view);
    } else {
      console.log('resume: checkout view is not ready.');
    }
  };
}

export default KlarnaCheckoutView;
