import { createContext, useContext, useEffect, useLayoutEffect, useRef, useState } from 'react';
import { AccessibilityInfo, Animated, Easing, StyleSheet, View } from 'react-native';

import { useTheme } from '../theme/ThemeProvider';
import { PaneLayoutProvider } from './useAdaptiveLayout';

import type { ReactNode } from 'react';
import type { StyleProp, ViewStyle } from 'react-native';
import type { SplitPaneLayouts } from './adaptiveLayout';

/** Close to a navigation push, so moving panes feels like the stack it stands in for. */
export const PANE_TRANSITION_MS = 350;

interface SplitPanesContextValue {
  layouts: SplitPaneLayouts;
  reduceMotion: boolean;
}

const SplitPanesContext = createContext<SplitPanesContextValue | null>(null);

function useReduceMotion() {
  const [reduceMotion, setReduceMotion] = useState(false);
  useEffect(() => {
    let mounted = true;
    void AccessibilityInfo.isReduceMotionEnabled().then((enabled) => {
      if (mounted) {
        setReduceMotion(enabled);
      }
    });
    const subscription = AccessibilityInfo.addEventListener('reduceMotionChanged', setReduceMotion);
    return () => {
      mounted = false;
      subscription.remove();
    };
  }, []);
  return reduceMotion;
}

interface SplitPanesProps {
  layouts: SplitPaneLayouts;
  /** `SplitPane` elements, each with a stable `key`; later panes draw above earlier ones. */
  children: ReactNode;
}

/**
 * Side-by-side panes divided at the fold (or the window centre), like a split view's columns.
 * Each `SplitPane` keeps its place in the tree when its slot changes, so content can move from one
 * side to the other (or be hidden) without remounting, keeping its state, data and scroll position.
 */
export function SplitPanes({ layouts, children }: SplitPanesProps) {
  const reduceMotion = useReduceMotion();
  return (
    <SplitPanesContext.Provider value={{ layouts, reduceMotion }}>
      <View style={styles.container}>{children}</View>
    </SplitPanesContext.Provider>
  );
}

export type SplitPaneSlot = 'leading' | 'trailing' | 'hidden';

interface SplitPaneProps {
  slot: SplitPaneSlot;
  /** Slides in from the trailing edge when mounted, like a pushed screen. */
  slidesIn?: boolean;
  children: ReactNode;
  style?: StyleProp<ViewStyle>;
  testID?: string;
}

/**
 * One pane of `SplitPanes`. Descendants lay out within it through `useAdaptiveLayout`. Moving to
 * another slot slides the pane there; a pane being hidden stays until the others have moved over it.
 */
export function SplitPane({ slot, slidesIn = false, children, style, testID }: SplitPaneProps) {
  const context = useContext(SplitPanesContext);
  if (!context) {
    throw new Error('SplitPane must be rendered inside SplitPanes');
  }
  const { layouts, reduceMotion } = context;
  const { colors } = useTheme();
  const animate = !reduceMotion;
  const left = slot === 'trailing' ? layouts.boundary : 0;
  const [translateX] = useState(
    () => new Animated.Value(slidesIn && animate ? layouts.trailing.windowWidth : 0)
  );
  const [lingeringSlot, setLingeringSlot] = useState<SplitPaneSlot | null>(null);
  const previous = useRef({ slot, left });
  const shownSlot = slot === 'hidden' && lingeringSlot ? lingeringSlot : slot;

  useEffect(() => {
    if (!slidesIn || !animate) {
      return;
    }
    Animated.timing(translateX, {
      toValue: 0,
      duration: PANE_TRANSITION_MS,
      easing: Easing.out(Easing.cubic),
      useNativeDriver: true,
    }).start();
    // Only on mount: later slot changes animate below.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  useLayoutEffect(() => {
    const from = previous.current;
    previous.current = { slot, left };
    if (from.slot === slot) {
      return undefined;
    }
    if (slot === 'hidden') {
      if (!animate || from.slot === 'hidden') {
        return undefined;
      }
      setLingeringSlot(from.slot);
      const timer = setTimeout(() => setLingeringSlot(null), PANE_TRANSITION_MS);
      return () => clearTimeout(timer);
    }
    setLingeringSlot(null);
    if (animate && from.slot !== 'hidden' && from.left !== left) {
      translateX.setValue(from.left - left);
      Animated.timing(translateX, {
        toValue: 0,
        duration: PANE_TRANSITION_MS,
        easing: Easing.out(Easing.cubic),
        useNativeDriver: true,
      }).start();
    }
    return undefined;
  }, [animate, left, slot, translateX]);

  const slotStyle =
    shownSlot === 'leading'
      ? [styles.pane, { left: 0, width: layouts.boundary }]
      : shownSlot === 'trailing'
        ? [
            styles.pane,
            styles.trailing,
            { left: layouts.boundary, right: 0, borderLeftColor: colors.divider },
          ]
        : styles.hidden;

  return (
    <Animated.View testID={testID} style={[slotStyle, style, { transform: [{ translateX }] }]}>
      <PaneLayoutProvider value={shownSlot === 'trailing' ? layouts.trailing : layouts.leading}>
        {children}
      </PaneLayoutProvider>
    </Animated.View>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
    overflow: 'hidden',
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
