import React, { useState } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { useTheme } from '../common/ui/Styles';

export type SignInEventKind =
  | 'instance'
  | 'token'
  | 'cancelled'
  | 'error'
  | 'info';

export type SignInLogEvent = {
  id: number;
  kind: SignInEventKind;
  label: string;
  title: string;
  detail?: string;
  json?: string;
  time: string;
};

const kindColors: Record<SignInEventKind, { bg: string; fg: string }> = {
  instance: { bg: '#DCEBFA', fg: '#0C447C' },
  token: { bg: '#DDF1D3', fg: '#27500A' },
  cancelled: { bg: '#FBEBCB', fg: '#633806' },
  error: { bg: '#FADADA', fg: '#791F1F' },
  info: { bg: '#E3E3E0', fg: '#444441' },
};

export default function EventCard({ event }: { event: SignInLogEvent }) {
  const theme = useTheme();
  const [expanded, setExpanded] = useState(false);
  const colors = kindColors[event.kind];
  return (
    <View style={[localStyles.card, { backgroundColor: theme.surface }]}>
      <View style={localStyles.header}>
        <View style={[localStyles.chip, { backgroundColor: colors.bg }]}>
          <Text style={[localStyles.chipText, { color: colors.fg }]}>
            {event.label}
          </Text>
        </View>
        <Text style={[localStyles.time, { color: theme.text }]}>
          {event.time}
        </Text>
      </View>
      <Text style={[localStyles.title, { color: theme.text }]}>
        {event.title}
      </Text>
      {event.detail ? (
        <Text style={[localStyles.detail, { color: theme.text }]}>
          {event.detail}
        </Text>
      ) : null}
      {event.json ? (
        <>
          <Pressable onPress={() => setExpanded((value) => !value)}>
            <Text style={[localStyles.toggle, { color: theme.text }]}>
              {expanded ? '▾ Hide full JSON' : '▸ Show full JSON'}
            </Text>
          </Pressable>
          {expanded ? (
            <Text selectable style={[localStyles.json, { color: theme.text }]}>
              {event.json}
            </Text>
          ) : null}
        </>
      ) : null}
    </View>
  );
}

const localStyles = StyleSheet.create({
  card: {
    borderRadius: 10,
    borderWidth: StyleSheet.hairlineWidth,
    borderColor: '#88888866',
    padding: 10,
    marginBottom: 8,
  },
  header: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
    marginBottom: 4,
  },
  chip: {
    borderRadius: 8,
    paddingHorizontal: 8,
    paddingVertical: 2,
  },
  chipText: {
    fontSize: 11,
    fontWeight: '600',
  },
  time: {
    fontSize: 11,
    opacity: 0.6,
  },
  title: {
    fontSize: 13,
  },
  detail: {
    fontSize: 12,
    opacity: 0.7,
    marginTop: 2,
  },
  toggle: {
    fontSize: 12,
    opacity: 0.6,
    marginTop: 6,
  },
  json: {
    fontFamily: 'Menlo',
    fontSize: 11,
    marginTop: 4,
  },
});
