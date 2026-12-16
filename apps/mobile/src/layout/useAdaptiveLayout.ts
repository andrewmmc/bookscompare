import { createContext, useContext, useMemo } from 'react';
import { Platform, useWindowDimensions } from 'react-native';
import { useReservedRegions } from 'react-native-reserved-regions';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import {
  computeAdaptiveLayout,
  findVerticalFold,
  getSpanPadding,
  getSplitPaneLayouts,
} from './adaptiveLayout';

import type { AdaptiveLayout, SpanPadding, SplitPaneLayouts } from './adaptiveLayout';

const PaneLayoutContext = createContext<AdaptiveLayout | null>(null);

/** Lays out descendants within one pane of a split view instead of the whole window. */
export const PaneLayoutProvider = PaneLayoutContext.Provider;

/**
 * Live layout for the current window: re-computes when the window resizes (iPhone Duo folding
 * or unfolding, Split View), when the side rail changes the safe area, and when the hinge fold
 * becomes active or inactive. Spans are in window coordinates, so apply them to full-width views.
 *
 * Requires a `ReservedRegionsProvider` covering the window (see `src/App.tsx`).
 */
export function useWindowLayout(): AdaptiveLayout {
  const { width: windowWidth } = useWindowDimensions();
  const { left, right } = useSafeAreaInsets();
  const regions = useReservedRegions();
  const fold = useMemo(() => findVerticalFold(regions), [regions]);
  const foldStart = fold?.start;
  const foldEnd = fold?.end;

  return useMemo(
    () =>
      computeAdaptiveLayout({
        windowWidth,
        insets: { left, right },
        fold:
          foldStart === undefined || foldEnd === undefined
            ? null
            : { start: foldStart, end: foldEnd },
      }),
    [windowWidth, left, right, foldStart, foldEnd]
  );
}

/**
 * Layout for the current container: the enclosing split-view pane (see `SplitPanes`), otherwise
 * the whole window. Spans are in the container's coordinates.
 */
export function useAdaptiveLayout(): AdaptiveLayout {
  const pane = useContext(PaneLayoutContext);
  const window = useWindowLayout();
  return pane ?? window;
}

/**
 * Leading and trailing panes while the window shows two columns (iPhone Duo open), otherwise null.
 * Always based on the whole window, even inside a pane.
 */
export function useSplitPaneLayouts(): SplitPaneLayouts | null {
  const layout = useWindowLayout();
  return useMemo(() => getSplitPaneLayouts(layout), [layout]);
}

/**
 * Bottom space to keep a non-scrolling view (snackbar, web view) clear of the tab bar. Scroll views
 * should rely on `contentInsetAdjustmentBehavior="automatic"` instead.
 *
 * On iOS each native tab has its own safe area, whose bottom includes the tab bar only while it runs
 * along the bottom (not in the iPhone Duo side rail). On Android, native tabs already pad their
 * content above the tab bar.
 */
export function useBottomBarInset(): number {
  const { bottom } = useSafeAreaInsets();
  return Platform.OS === 'ios' ? bottom : 0;
}

/** Horizontal padding that keeps a full-width view's content in the readable span. */
export function useReadablePadding(margin = 0): SpanPadding {
  const { readable, windowWidth } = useAdaptiveLayout();
  return useMemo(
    () => getSpanPadding(readable, windowWidth, margin),
    [readable, windowWidth, margin]
  );
}

/**
 * Horizontal margins that shrink a full-bleed view (web view, camera preview) to the pane beside
 * an active fold. Zero when there is no fold, so the view still fills the window.
 */
export function usePaneMargins(): { marginLeft: number; marginRight: number } {
  const { pane, windowWidth } = useAdaptiveLayout();
  const { paddingLeft, paddingRight } = getSpanPadding(pane, windowWidth);
  return useMemo(
    () => ({ marginLeft: paddingLeft, marginRight: paddingRight }),
    [paddingLeft, paddingRight]
  );
}

/**
 * Horizontal margins that keep a full-bleed view that cannot inset its own content (a web page)
 * clear of both an active fold and the side rail.
 */
export function useSafePaneMargins(): { marginLeft: number; marginRight: number } {
  const { safePane, windowWidth } = useAdaptiveLayout();
  const { paddingLeft, paddingRight } = getSpanPadding(safePane, windowWidth);
  return useMemo(
    () => ({ marginLeft: paddingLeft, marginRight: paddingRight }),
    [paddingLeft, paddingRight]
  );
}
