import { useTranslation } from 'react-i18next';
import { StyleSheet, Text, View } from 'react-native';

import { useReadablePadding } from '../layout/useAdaptiveLayout';
import { spacing } from '../theme/spacing';
import { useTheme } from '../theme/ThemeProvider';
import { typography } from '../theme/typography';

/** Placeholder shown while preferences and the first iCloud sync load, shaped like the home screen. */
export function AppStartupSkeleton() {
  const { t } = useTranslation('common');
  const { colors } = useTheme();
  const contentPadding = useReadablePadding(spacing.lg);

  return (
    <View
      testID="app-startup-skeleton"
      style={[styles.startupScreen, contentPadding, { backgroundColor: colors.canvas }]}
    >
      <View style={styles.startupContent}>
        <View style={[styles.startupIconCircle, { backgroundColor: colors.highlightSoft }]}>
          <View style={[styles.startupIconGlyph, { backgroundColor: colors.accent }]} />
        </View>
        <Text style={[styles.startupTitle, { color: colors.ink }]}>{t('common:app.brand')}</Text>
        <View style={styles.startupBody}>
          <View style={[styles.startupLeadBar, { backgroundColor: colors.highlightSoft }]} />
          <View style={[styles.startupLeadBarShort, { backgroundColor: colors.highlightSoft }]} />
          <View style={styles.startupInputRow}>
            <View style={[styles.startupInput, { backgroundColor: colors.controlBackground }]} />
            <View
              style={[styles.startupCircleButton, { backgroundColor: colors.controlBackground }]}
            />
          </View>
          <View style={[styles.startupButton, { backgroundColor: colors.accent }]} />
        </View>
      </View>
      <Text style={[styles.startupLabel, { color: colors.inkMuted }]}>
        {t('common:loading.defaultLabel')}
      </Text>
    </View>
  );
}

const styles = StyleSheet.create({
  startupScreen: {
    flex: 1,
    paddingTop: spacing.xxl * 2,
    paddingBottom: spacing.xl,
    justifyContent: 'space-between',
  },
  startupContent: {
    alignItems: 'center',
  },
  startupIconCircle: {
    width: 72,
    height: 72,
    borderRadius: 36,
    alignItems: 'center',
    justifyContent: 'center',
  },
  startupIconGlyph: {
    width: 26,
    height: 26,
    borderRadius: 13,
  },
  startupTitle: {
    ...typography.title2,
    marginTop: spacing.md,
    textAlign: 'center',
  },
  startupBody: {
    width: '100%',
    maxWidth: 360,
    marginTop: spacing.xxl,
  },
  startupLeadBar: {
    height: 18,
    borderRadius: 9,
    width: '100%',
  },
  startupLeadBarShort: {
    height: 18,
    borderRadius: 9,
    width: '72%',
    marginTop: spacing.sm,
    alignSelf: 'center',
  },
  startupInputRow: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: spacing.sm,
    marginTop: spacing.xxl,
  },
  startupInput: {
    flex: 1,
    height: 56,
    borderRadius: 16,
  },
  startupCircleButton: {
    width: 44,
    height: 44,
    borderRadius: 22,
  },
  startupButton: {
    height: 52,
    borderRadius: 16,
    marginTop: spacing.lg,
  },
  startupLabel: {
    ...typography.footnote,
    textAlign: 'center',
  },
});
