import { GlassView, isLiquidGlassAvailable } from 'expo-glass-effect';
import { StyleSheet, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { spacing } from '../theme/spacing';
import { useTheme } from '../theme/ThemeProvider';
import { typography } from '../theme/typography';
import { getSpanPadding } from './adaptiveLayout';
import { useAdaptiveLayout } from './useAdaptiveLayout';

import type { ReactNode } from 'react';

interface PaneHeaderProps {
  title: string;
  /** Large title, for the pane a tab opens on. */
  large?: boolean;
  /** Bar buttons, grouped on one glass capsule like native header items. */
  trailing?: ReactNode;
  testID?: string;
}

function BarButtonGroup({ children }: { children: ReactNode }) {
  const { colors, scheme } = useTheme();

  if (isLiquidGlassAvailable()) {
    return (
      <GlassView isInteractive colorScheme={scheme} style={styles.group}>
        {children}
      </GlassView>
    );
  }
  return (
    <View
      style={[
        styles.group,
        styles.groupFallback,
        { backgroundColor: colors.controlBackground, shadowColor: colors.shadow },
      ]}
    >
      {children}
    </View>
  );
}

/**
 * Top bar for one pane of `SplitPanes`, in place of the stack header, which would span both panes.
 * Keep it inside the pane so it stays within the pane's columns and below the status bar.
 */
export function PaneHeader({ title, large = false, trailing, testID }: PaneHeaderProps) {
  const { colors } = useTheme();
  const { top } = useSafeAreaInsets();
  const layout = useAdaptiveLayout();
  const [column] = layout.columns;
  const padding = column ? getSpanPadding(column, layout.windowWidth, spacing.md) : null;

  return (
    <View
      testID={testID}
      style={[styles.bar, padding, { paddingTop: Math.max(top, spacing.md) + spacing.sm }]}
    >
      <Text
        accessibilityRole="header"
        numberOfLines={1}
        style={[
          large ? typography.largeTitle : typography.title2,
          styles.title,
          { color: colors.ink },
        ]}
      >
        {title}
      </Text>
      {trailing ? <BarButtonGroup>{trailing}</BarButtonGroup> : null}
    </View>
  );
}

const styles = StyleSheet.create({
  bar: {
    minHeight: 52,
    flexDirection: 'row',
    alignItems: 'center',
    gap: spacing.sm,
    paddingBottom: spacing.xs,
  },
  title: {
    flex: 1,
  },
  group: {
    minHeight: 44,
    minWidth: 44,
    borderRadius: 22,
    paddingHorizontal: spacing.xxs,
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'center',
  },
  groupFallback: {
    shadowOpacity: 0.12,
    shadowRadius: 8,
    shadowOffset: { width: 0, height: 2 },
    elevation: 3,
  },
});
