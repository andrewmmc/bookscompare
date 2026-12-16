import { createContext, useContext } from 'react';
import { StyleSheet, View } from 'react-native';

import { useTheme } from '../theme/ThemeProvider';
import { PaneLayoutProvider } from './useAdaptiveLayout';

import type { ReactNode } from 'react';
import type { StyleProp, ViewStyle } from 'react-native';
import type { SplitPaneLayouts } from './adaptiveLayout';

const SplitLayoutsContext = createContext<SplitPaneLayouts | null>(null);

interface SplitPanesProps {
  layouts: SplitPaneLayouts;
  /** `SplitPane` elements, each with a stable `key`. */
  children: ReactNode;
}

/**
 * Side-by-side panes divided at the fold (or the window centre), like a split view's columns.
 * Each `SplitPane` keeps its place in the tree when its slot changes, so content can move from one
 * side to the other (or be hidden) without remounting, keeping its state, data and scroll position.
 */
export function SplitPanes({ layouts, children }: SplitPanesProps) {
  return (
    <SplitLayoutsContext.Provider value={layouts}>
      <View style={styles.container}>{children}</View>
    </SplitLayoutsContext.Provider>
  );
}

export type SplitPaneSlot = 'leading' | 'trailing' | 'hidden';

interface SplitPaneProps {
  slot: SplitPaneSlot;
  children: ReactNode;
  style?: StyleProp<ViewStyle>;
  testID?: string;
}

/** One pane of `SplitPanes`. Descendants lay out within it through `useAdaptiveLayout`. */
export function SplitPane({ slot, children, style, testID }: SplitPaneProps) {
  const layouts = useContext(SplitLayoutsContext);
  const { colors } = useTheme();
  if (!layouts) {
    throw new Error('SplitPane must be rendered inside SplitPanes');
  }

  const slotStyle =
    slot === 'leading'
      ? [styles.pane, { left: 0, width: layouts.boundary }]
      : slot === 'trailing'
        ? [
            styles.pane,
            styles.trailing,
            { left: layouts.boundary, right: 0, borderLeftColor: colors.divider },
          ]
        : styles.hidden;

  return (
    <View testID={testID} style={[slotStyle, style]}>
      <PaneLayoutProvider value={slot === 'trailing' ? layouts.trailing : layouts.leading}>
        {children}
      </PaneLayoutProvider>
    </View>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
  },
  pane: {
    position: 'absolute',
    top: 0,
    bottom: 0,
  },
  trailing: {
    borderLeftWidth: StyleSheet.hairlineWidth,
  },
  hidden: {
    display: 'none',
  },
});
