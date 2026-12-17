import React, { useRef, useState } from 'react';
import { NativeModules, Platform, Text, View } from 'react-native';
import {
  KlarnaPaymentsSDKError,
  KlarnaPaymentView,
} from 'react-native-klarna-inapp-sdk';
import styles, { useTheme } from '../common/ui/Styles';
import testProps from '../common/util/TestProps';
import Button from '../common/ui/view/Button';

interface PaymentsContainerProps {
  clientToken: string;
  paymentMethodName: string;
  category?: string;
}

export default function PaymentsContainer(props: PaymentsContainerProps) {
  const theme = useTheme();
  const paymentViewRef = useRef<KlarnaPaymentView>(null);
  const [eventState, setEventState] = useState<string>();

  const onEvent = (...params: Array<string | boolean | null>) => {
    console.log('onEvent', params);
    setEventState(params.join(', '));
  };

  const actionButtons = () => {
    return (
      <View style={styles.buttonsContainer}>
        <Button
          onPress={() => {
            paymentViewRef.current?.initialize(props.clientToken);

            //You can skip this line, it's for integration testing purposes by Klarna.
            if (
              Platform.OS === 'android' &&
              NativeModules.DebugWebViewModule !== undefined &&
              NativeModules.DebugWebViewModule !== null
            ) {
              NativeModules.DebugWebViewModule.enable();
            }
          }}
          title="Init."
          {...testProps('initButton_' + props.paymentMethodName)}
        />
        <Button
          onPress={() => {
            paymentViewRef.current?.load();
          }}
          title="Load"
          {...testProps('loadButton_' + props.paymentMethodName)}
        />
        <Button
          onPress={() => {
            paymentViewRef.current?.authorize();
          }}
          title="Authorize"
          {...testProps('authorizeButton_' + props.paymentMethodName)}
        />
        <Button
          onPress={() => {
            paymentViewRef.current?.reauthorize();
          }}
          title="Reauthorize"
          {...testProps('reauthorizeButton_' + props.paymentMethodName)}
        />
        <Button
          onPress={() => {
            paymentViewRef.current?.finalize();
          }}
          title="Finalize"
          {...testProps('finalizeButton_' + props.paymentMethodName)}
        />
      </View>
    );
  };

  const renderPaymentMethod = () => {
    return (
      <View style={styles.container} key={props.paymentMethodName}>
        <Text style={[styles.title, { color: theme.text }]}>
          {props.paymentMethodName}
        </Text>
        <View style={styles.paymentContainer}>
          <KlarnaPaymentView
            ref={paymentViewRef}
            style={styles.paymentView}
            category={props.category}
            returnUrl={'test-app://'}
            onInitialized={() => {
              onEvent('onInitialized');
            }}
            onLoaded={() => {
              onEvent('onLoaded');
            }}
            onLoadedPaymentReview={() => {
              onEvent('onLoadedPaymentReview');
            }}
            onAuthorized={(approved, authToken, finalizeRequired) => {
              onEvent('onAuthorized', approved, authToken, finalizeRequired);
            }}
            onReauthorized={(approved, authToken) => {
              onEvent('onReauthorized', approved, authToken);
            }}
            onFinalized={(approved, authToken) => {
              onEvent('onFinalized', approved, authToken);
            }}
            onError={(error: KlarnaPaymentsSDKError) => {
              onEvent('onError', JSON.stringify(error));
            }}
          />
        </View>
        {actionButtons()}
        <Text
          style={{ color: theme.text }}
          {...testProps('state_' + props.paymentMethodName)}
        >
          {eventState}
        </Text>
      </View>
    );
  };

  return renderPaymentMethod();
}
