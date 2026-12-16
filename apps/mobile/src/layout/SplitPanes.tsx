import { StyleSheet, View } from 'react-native';

import { useTheme } from '../theme/ThemeProvider';
import { PaneLayoutProvider } from './useAdaptiveLayout';

import type { ReactNode } from 'react';
import type { StyleProp, ViewStyle } from 'react-native';
import type { SplitPaneLayouts } from './adaptiveLayout';

interface SplitPanesProps {
  layouts: SplitPaneLayouts;
  leading: ReactNode;
  trailing: ReactNode;
  leadingStyle?: StyleProp<ViewStyle>;
  trailingStyle?: StyleProp<ViewStyle>;
}

/**
 * Side-by-side panes divided at the fold (or the window centre), like a split view's primary and
 * secondary columns. Descendants of each pane lay out within it through `useAdaptiveLayout`.
 */
export function SplitPanes({
  layouts,
  leading,
  trailing,
  leadingStyle,
  trailingStyle,
}: SplitPanesProps) {
  const { colors } = useTheme();

  return (
    <View style={styles.row}>
      <View testID="split-leading-pane" style={[{ width: layouts.boundary }, leadingStyle]}>
        <PaneLayoutProvider value={layouts.leading}>{leading}</PaneLayoutProvider>
      </View>
      <View
        testID="split-trailing-pane"
        style={[styles.trailing, { borderLeftColor: colors.divider }, trailingStyle]}
      >
        <PaneLayoutProvider value={layouts.trailing}>{trailing}</PaneLayoutProvider>
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  row: {
    flex: 1,
    flexDirection: 'row',
  },
  trailing: {
    flex: 1,
    borderLeftWidth: StyleSheet.hairlineWidth,
  },
});
