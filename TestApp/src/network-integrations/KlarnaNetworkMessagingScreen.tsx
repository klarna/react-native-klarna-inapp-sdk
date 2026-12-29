import { useRoute } from '@react-navigation/native';
import type { NativeStackScreenProps } from '@react-navigation/native-stack';
import React, { useState } from 'react';
import { ScrollView, Text, TextInput, View } from 'react-native';
import type { AppStackParamList } from '../../App';
import styles, { useTheme } from '../common/ui/Styles';
import Button from '../common/ui/view/Button';
import OptionPicker from '../common/ui/view/OptionPicker';
import testProps from '../common/util/TestProps';
import {
  KlarnaMessagingPlacementView,
  KlarnaMessagingBadgeAlignment,
  KlarnaMessagingPlacementType,
  KlarnaMessagingTextAlignment,
  KlarnaTheme,
} from '@klarna/react-native-klarna-network-messaging';
import networkStyles from './Styles/NetworkIntegrationStyles';
import {
  formatPrequalificationError,
  formatPrequalificationResult,
} from './prequalificationDisplay';

type RouteProp = NativeStackScreenProps<
  AppStackParamList,
  'KlarnaNetworkMessaging'
>['route'];

const OPERATIONS = ['Placement View', 'Prequalification'] as const;
type Operation = (typeof OPERATIONS)[number];

const PLACEMENT_TYPES = [
  KlarnaMessagingPlacementType.CreditPromotionAutoSize,
  KlarnaMessagingPlacementType.CreditPromotionBadge,
] as const;

const THEMES = [
  KlarnaTheme.Automatic,
  KlarnaTheme.Light,
  KlarnaTheme.Dark,
] as const;

const DEFAULT = 'Default';
const TEXT_ALIGNMENTS = [
  DEFAULT,
  KlarnaMessagingTextAlignment.Start,
  KlarnaMessagingTextAlignment.Center,
  KlarnaMessagingTextAlignment.End,
] as const;
const BADGE_ALIGNMENTS = [
  DEFAULT,
  KlarnaMessagingBadgeAlignment.Start,
  KlarnaMessagingBadgeAlignment.End,
  KlarnaMessagingBadgeAlignment.StartOfText,
] as const;
const FONTS = [DEFAULT, 'Pacifico-Regular', 'Unknown-Font'] as const;
const TEXT_COLORS = { Default: undefined, Red: '#D32F2F', Green: '#2E7D32' };
const BACKGROUNDS = { None: undefined, Gray: '#CCCCCC', Pink: '#FFB3C7' };

export default function KlarnaNetworkMessagingScreen() {
  const route = useRoute<RouteProp>();
  const { sdk } = route.params;
  const theme = useTheme();

  const [placementType, setPlacementType] =
    useState<KlarnaMessagingPlacementType>(PLACEMENT_TYPES[0]);
  const [messagingTheme, setMessagingTheme] = useState<KlarnaTheme>(THEMES[1]);
  const [textAlignment, setTextAlignment] =
    useState<(typeof TEXT_ALIGNMENTS)[number]>(DEFAULT);
  const [badgeAlignment, setBadgeAlignment] =
    useState<(typeof BADGE_ALIGNMENTS)[number]>(DEFAULT);
  const [fontFamily, setFontFamily] = useState<(typeof FONTS)[number]>(DEFAULT);
  const [fontSize, setFontSize] = useState('');
  const [textColor, setTextColor] =
    useState<keyof typeof TEXT_COLORS>('Default');
  const [background, setBackground] =
    useState<keyof typeof BACKGROUNDS>('None');
  const [amount, setAmount] = useState('9999');
  const [currency, setCurrency] = useState('USD');
  const [lastError, setLastError] = useState<string | null>(null);
  const [showView, setShowView] = useState(false);
  const [operation, setOperation] = useState<Operation>(OPERATIONS[0]);
  const [prequalLoading, setPrequalLoading] = useState(false);
  const [prequalResult, setPrequalResult] = useState<string | null>(null);
  const [prequalError, setPrequalError] = useState<string | null>(null);

  const parsedAmount = Number(amount);
  const isAmountValid = !Number.isNaN(parsedAmount) && parsedAmount > 0;
  const isPlacementView = operation === 'Placement View';

  const initiatePrequalification = async () => {
    setPrequalResult(null);
    setPrequalError(null);
    setPrequalLoading(true);
    try {
      const result = await sdk.messaging.prequalification.initiate({
        amount: parsedAmount,
        currency,
      });
      setPrequalResult(formatPrequalificationResult(result));
    } catch (error) {
      console.log('Prequalification error:', error);
      setPrequalError(formatPrequalificationError(error));
    } finally {
      setPrequalLoading(false);
    }
  };

  return (
    <ScrollView
      contentInsetAdjustmentBehavior="automatic"
      style={[styles.scrollView, { backgroundColor: theme.background }]}
    >
      <View style={networkStyles.container}>
        <Text
          style={[
            styles.title,
            networkStyles.sectionTitle,
            { color: theme.text },
          ]}
        >
          Configuration
        </Text>

        <OptionPicker
          label="Operation"
          options={OPERATIONS}
          selected={operation}
          onSelect={setOperation}
          disabled={prequalLoading}
        />

        {isPlacementView && (
          <>
            <OptionPicker
              label="Placement Type"
              options={PLACEMENT_TYPES}
              selected={placementType}
              onSelect={setPlacementType}
            />

            <OptionPicker
              label="Theme"
              options={THEMES}
              selected={messagingTheme}
              onSelect={setMessagingTheme}
            />

            <OptionPicker
              label="Text Alignment"
              options={TEXT_ALIGNMENTS}
              selected={textAlignment}
              onSelect={setTextAlignment}
            />

            <OptionPicker
              label="Badge Alignment"
              options={BADGE_ALIGNMENTS}
              selected={badgeAlignment}
              onSelect={setBadgeAlignment}
            />

            <OptionPicker
              label="Font"
              options={FONTS}
              selected={fontFamily}
              onSelect={setFontFamily}
            />

            <OptionPicker
              label="Text Color"
              options={Object.keys(TEXT_COLORS) as (keyof typeof TEXT_COLORS)[]}
              selected={textColor}
              onSelect={setTextColor}
            />

            <OptionPicker
              label="Background"
              options={Object.keys(BACKGROUNDS) as (keyof typeof BACKGROUNDS)[]}
              selected={background}
              onSelect={setBackground}
            />

            <View style={networkStyles.fieldContainer}>
              <Text
                style={[
                  styles.title,
                  networkStyles.fieldLabel,
                  { color: theme.text },
                ]}
              >
                Font Size (empty = default)
              </Text>
              <TextInput
                {...testProps('messagingFontSize')}
                style={[styles.tokenInput, { color: theme.text }]}
                placeholderTextColor={theme.placeholder}
                value={fontSize}
                placeholder="e.g. 20"
                onChangeText={setFontSize}
                keyboardType="numeric"
              />
            </View>
          </>
        )}

        <View style={networkStyles.fieldContainer}>
          <Text
            style={[
              styles.title,
              networkStyles.fieldLabel,
              { color: theme.text },
            ]}
          >
            Amount (minor units)
          </Text>
          <TextInput
            {...testProps('messagingAmount')}
            style={[styles.tokenInput, { color: theme.text }]}
            placeholderTextColor={theme.placeholder}
            value={amount}
            placeholder="e.g. 9999"
            onChangeText={setAmount}
            keyboardType="numeric"
          />
        </View>

        <View style={networkStyles.fieldContainer}>
          <Text
            style={[
              styles.title,
              networkStyles.fieldLabel,
              { color: theme.text },
            ]}
          >
            Currency
          </Text>
          <TextInput
            {...testProps('messagingCurrency')}
            style={[styles.tokenInput, { color: theme.text }]}
            placeholderTextColor={theme.placeholder}
            value={currency}
            placeholder="e.g. USD"
            onChangeText={setCurrency}
            autoCapitalize="characters"
          />
        </View>

        {isPlacementView ? (
          <>
            <View style={networkStyles.buttonSpacing}>
              <Button
                title="Render"
                onPress={() => {
                  setLastError(null);
                  setShowView(true);
                }}
              />
            </View>

            <Text
              style={[
                styles.title,
                networkStyles.sectionTitle,
                { color: theme.text },
              ]}
            >
              Preview
            </Text>

            {showView && isAmountValid && currency.length > 0 ? (
              <View style={networkStyles.previewContainer}>
                <KlarnaMessagingPlacementView
                  instance={sdk}
                  configuration={{
                    type: placementType,
                    theme: messagingTheme,
                    amount: parsedAmount,
                    currency,
                    style: {
                      textAlignment:
                        textAlignment === DEFAULT ? undefined : textAlignment,
                      badgeAlignment:
                        badgeAlignment === DEFAULT ? undefined : badgeAlignment,
                      fontFamily:
                        fontFamily === DEFAULT ? undefined : fontFamily,
                      fontSize: fontSize === '' ? undefined : Number(fontSize),
                      textColor: TEXT_COLORS[textColor],
                    },
                  }}
                  style={{ backgroundColor: BACKGROUNDS[background] }}
                  onError={(error) => {
                    console.log('KlarnaMessagingPlacementView error:', error);
                    setLastError(`${error.name}: ${error.message}`);
                  }}
                />
              </View>
            ) : (
              <Text style={networkStyles.hint}>
                {showView
                  ? 'Enter a valid amount and currency to render the placement.'
                  : 'Press Render to display the messaging placement.'}
              </Text>
            )}

            {lastError && (
              <View style={networkStyles.errorContainer}>
                <Text style={networkStyles.errorTitle}>Last Error</Text>
                <Text
                  {...testProps('messagingError')}
                  style={networkStyles.errorText}
                >
                  {lastError}
                </Text>
              </View>
            )}
          </>
        ) : (
          <>
            <View
              style={networkStyles.buttonSpacing}
              {...testProps('prequalInitiate')}
            >
              <Button
                title="Initiate prequalification"
                disabled={
                  prequalLoading ||
                  amount.trim().length === 0 ||
                  currency.trim().length === 0
                }
                onPress={initiatePrequalification}
              />
            </View>

            {prequalResult && (
              <View style={networkStyles.infoContainer}>
                <Text style={networkStyles.infoTitle}>
                  Prequalification Result
                </Text>
                <Text
                  {...testProps('prequalResult')}
                  style={networkStyles.infoText}
                >
                  {prequalResult}
                </Text>
              </View>
            )}

            {prequalError && (
              <View style={networkStyles.errorContainer}>
                <Text style={networkStyles.errorTitle}>
                  Prequalification Error
                </Text>
                <Text
                  {...testProps('prequalError')}
                  style={networkStyles.errorText}
                >
                  {prequalError}
                </Text>
              </View>
            )}
          </>
        )}

        <View style={networkStyles.infoContainer}>
          <Text style={networkStyles.infoTitle}>SDK Info</Text>
          <Text style={networkStyles.infoText}>
            Initialized with client ID from Klarna Network Core
          </Text>
        </View>
      </View>
    </ScrollView>
  );
}
