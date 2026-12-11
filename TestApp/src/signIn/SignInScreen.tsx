import React, { useRef, useState } from 'react';
import { Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import Clipboard from '@react-native-clipboard/clipboard';
import styles, { useTheme } from '../common/ui/Styles';
import OptionPicker from '../common/ui/view/OptionPicker';
import TextField from '../common/ui/view/TextField';
import { KlarnaSignInSDK } from 'react-native-klarna-inapp-sdk';
import { KlarnaEnvironment } from 'react-native-klarna-inapp-sdk';
import { KlarnaRegion } from 'react-native-klarna-inapp-sdk';
import EventCard, { SignInEventKind, SignInLogEvent } from './EventCard';

const environments = Object.values(KlarnaEnvironment);
const regions = Object.values(KlarnaRegion);

function maskToken(token?: string): string | undefined {
  if (!token) {
    return token;
  }
  return token.length > 12
    ? `${token.slice(0, 8)}…${token.slice(-4)} (masked)`
    : '•••••••• (masked)';
}

const SENSITIVE_TOKEN_FIELDS = ['access_token', 'refresh_token', 'id_token'];

function redactSignInEvent<T extends { params?: Record<string, any> }>(
  event: T
): T {
  const token = event.params?.KlarnaSignInToken;
  if (token == null || typeof token !== 'object') {
    return event;
  }
  const redactedToken: Record<string, unknown> = { ...token };
  for (const key of SENSITIVE_TOKEN_FIELDS) {
    if (typeof redactedToken[key] === 'string') {
      redactedToken[key] = maskToken(redactedToken[key] as string);
    }
  }
  return {
    ...event,
    params: {
      ...event.params,
      KlarnaSignInToken: redactedToken,
    },
  };
}

export default function SignInScreen() {
  const theme = useTheme();

  const [environment, setEnvironment] = useState<KlarnaEnvironment>(
    KlarnaEnvironment.Playground
  );
  const [region, setRegion] = useState<KlarnaRegion>(KlarnaRegion.EU);
  const [returnUrl, setReturnUrl] = useState('test-app://siwk');
  const [clientId, setClientId] = useState('');
  const [scope, setScope] = useState('');
  const [market, setMarket] = useState('');
  const [locale, setLocale] = useState('');
  const [redirectUrl, setRedirectUrl] = useState('in-app-test://siwk');
  const [tokenizationId, setTokenizationId] = useState('');
  const [events, setEvents] = useState<SignInLogEvent[]>([]);
  const [klarnaSignIn, setKlarnaSignIn] = useState<KlarnaSignInSDK | null>(
    null
  );
  const nextEventId = useRef(0);

  const addEvent = (
    kind: SignInEventKind,
    label: string,
    title: string,
    detail?: string,
    payload?: unknown
  ) => {
    const event: SignInLogEvent = {
      id: nextEventId.current++,
      kind,
      label,
      title,
      detail,
      json:
        payload === undefined ? undefined : JSON.stringify(payload, null, 2),
      time: new Date().toLocaleTimeString(),
    };
    setEvents((previous) => [event, ...previous]);
  };

  const addError = (title: string, e: any) => {
    console.error(title, e);
    addEvent(
      'error',
      e?.isFatal ? 'Error · fatal' : 'Error',
      e?.name ?? title,
      e?.message,
      e
    );
  };

  function handleInitialise() {
    if (klarnaSignIn != null) {
      console.log(
        'Disposing of previous KlarnaSignIn instance: ',
        klarnaSignIn.instanceId
      );
      klarnaSignIn.dispose();
      setKlarnaSignIn(null);
    }
    KlarnaSignInSDK.createInstance({ environment, region, returnUrl })
      .then((instance) => {
        console.log('KlarnaSignIn instance created: ', instance);
        setKlarnaSignIn(instance);
        addEvent(
          'instance',
          'Instance',
          `Created ${instance.instanceId}`,
          `${environment} · ${region} · ${returnUrl}`
        );
      })
      .catch((e) => addError('KlarnaSignIn instance creation failed', e));
  }

  function handleSignIn() {
    if (klarnaSignIn == null) {
      addEvent('info', 'Info', 'Initialise the instance first');
      return;
    }
    klarnaSignIn
      .signIn({
        clientId,
        scope,
        market,
        locale,
        redirectUrl,
        tokenizationId,
      })
      .then((r) => {
        const redacted = redactSignInEvent(r);
        console.log(
          'Sign in event received: ',
          JSON.stringify(redacted, null, 2)
        );
        switch (r.action) {
          case 'KlarnaSignInUserCancelled':
            addEvent('cancelled', 'Cancelled', 'User cancelled sign in');
            break;
          case 'KlarnaSignInToken':
            addEvent(
              'token',
              'Token',
              `access_token: ${maskToken(
                r.params?.KlarnaSignInToken?.access_token
              )}`,
              undefined,
              redacted
            );
            break;
          default:
            addEvent('info', 'Event', r.action, undefined, redacted);
            break;
        }
      })
      .catch((e) => addError('Sign in failed with error', e));
  }

  const field = (
    label: string,
    value: string,
    onChangeText: (text: string) => void,
    placeholder?: string
  ) => (
    <TextField
      label={label}
      value={value}
      onChangeText={onChangeText}
      placeholder={placeholder}
      containerStyle={localStyles.field}
      labelStyle={localStyles.fieldLabel}
      inputStyle={[localStyles.input, { backgroundColor: theme.background }]}
      testID={`${label}Input`}
    />
  );

  const sectionTitle = (title: string) => (
    <Text style={[localStyles.sectionTitle, { color: theme.text }]}>
      {title}
    </Text>
  );

  return (
    <ScrollView
      contentInsetAdjustmentBehavior="automatic"
      contentContainerStyle={localStyles.content}
      keyboardShouldPersistTaps="handled"
      style={[styles.scrollView, { backgroundColor: theme.background }]}
    >
      {sectionTitle('INSTANCE')}
      <View style={[localStyles.card, { backgroundColor: theme.surface }]}>
        <OptionPicker
          label="Environment"
          labelStyle={localStyles.fieldLabel}
          options={environments}
          selected={environment}
          onSelect={setEnvironment}
        />
        <OptionPicker
          label="Region"
          labelStyle={localStyles.fieldLabel}
          options={regions}
          selected={region}
          onSelect={setRegion}
          formatOption={(value) => value.toUpperCase()}
        />
        {field('Return URL', returnUrl, setReturnUrl, 'test-app://siwk')}
        <Text style={[localStyles.status, { color: theme.text }]}>
          {klarnaSignIn
            ? `● Ready · ${klarnaSignIn.instanceId}`
            : '○ Not initialised'}
        </Text>
      </View>

      {sectionTitle('SIGN-IN REQUEST')}
      <View style={[localStyles.card, { backgroundColor: theme.surface }]}>
        {field('Client ID', clientId, setClientId, 'Enter Client ID')}
        {field('Scope', scope, setScope, 'Enter Scope')}
        <View style={localStyles.row}>
          <View style={localStyles.rowItem}>
            {field('Market', market, setMarket, 'SE')}
          </View>
          <View style={localStyles.rowItem}>
            {field('Locale', locale, setLocale, 'en-SE')}
          </View>
        </View>
        {field(
          'Redirect URL',
          redirectUrl,
          setRedirectUrl,
          'in-app-test://siwk'
        )}
        {field(
          'Tokenization ID',
          tokenizationId,
          setTokenizationId,
          'Optional'
        )}
      </View>

      <View style={localStyles.buttons}>
        <Pressable
          style={[localStyles.button, { borderColor: theme.text }]}
          onPress={handleInitialise}
        >
          <Text style={[localStyles.buttonText, { color: theme.text }]}>
            Initialise
          </Text>
        </Pressable>
        <Pressable
          style={[
            localStyles.button,
            { backgroundColor: theme.text, borderColor: theme.text },
          ]}
          onPress={() => {
            console.log(
              'Klarna sign in with KlarnaMobileSDK should start now on the native side'
            );
            handleSignIn();
          }}
        >
          <Text style={[localStyles.buttonText, { color: theme.surface }]}>
            Sign In
          </Text>
        </Pressable>
      </View>

      <View style={localStyles.logHeader}>
        {sectionTitle('EVENTS')}
        <View style={localStyles.logActions}>
          <Pressable
            onPress={() =>
              Clipboard.setString(
                events
                  .map(
                    (e) => `${e.time} ${e.label}: ${e.title}\n${e.json ?? ''}`
                  )
                  .join('\n')
              )
            }
          >
            <Text style={[localStyles.logAction, { color: theme.text }]}>
              Copy all
            </Text>
          </Pressable>
          <Pressable onPress={() => setEvents([])}>
            <Text style={[localStyles.logAction, { color: theme.text }]}>
              Clear
            </Text>
          </Pressable>
        </View>
      </View>
      {events.length === 0 ? (
        <Text style={[localStyles.empty, { color: theme.text }]}>
          Events from the sign-in flow show up here.
        </Text>
      ) : (
        events.map((event) => <EventCard key={event.id} event={event} />)
      )}
    </ScrollView>
  );
}

const localStyles = StyleSheet.create({
  content: {
    padding: 16,
    paddingBottom: 32,
  },
  sectionTitle: {
    fontSize: 11,
    fontWeight: '600',
    letterSpacing: 0.5,
    opacity: 0.6,
    marginBottom: 6,
  },
  card: {
    borderRadius: 12,
    padding: 12,
    marginBottom: 16,
  },
  field: {
    marginBottom: 10,
  },
  fieldLabel: {
    fontSize: 11,
    opacity: 0.6,
    marginBottom: 2,
    textAlign: 'left',
  },
  input: {
    height: 36,
    borderRadius: 6,
    borderWidth: StyleSheet.hairlineWidth,
    paddingVertical: 0,
    paddingHorizontal: 8,
    fontSize: 13,
  },
  row: {
    flexDirection: 'row',
    gap: 8,
  },
  rowItem: {
    flex: 1,
  },
  status: {
    fontSize: 12,
    opacity: 0.7,
  },
  buttons: {
    flexDirection: 'row',
    gap: 8,
    marginBottom: 20,
  },
  button: {
    flex: 1,
    height: 40,
    borderRadius: 8,
    borderWidth: 1,
    alignItems: 'center',
    justifyContent: 'center',
  },
  buttonText: {
    fontSize: 14,
    fontWeight: '600',
  },
  logHeader: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
  },
  logActions: {
    flexDirection: 'row',
    gap: 16,
    marginBottom: 6,
  },
  logAction: {
    fontSize: 12,
    opacity: 0.7,
  },
  empty: {
    fontSize: 12,
    opacity: 0.6,
  },
});
