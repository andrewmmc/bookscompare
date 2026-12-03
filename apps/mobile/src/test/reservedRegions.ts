import { useReservedRegions } from 'react-native-reserved-regions';

import type { ReservedRegion } from 'react-native-reserved-regions';

/** iPhone Duo's hinge on `WIDE_WINDOW` while partially folded, in window coordinates. */
export const WIDE_WINDOW_FOLD = { start: 430, end: 470 };

/**
 * Simulates an active vertical fold (iPhone Duo partially open). `jest.setup.ts` mocks
 * `react-native-reserved-regions` and resets it to no regions after each test.
 */
export function setTestFold({ start, end } = WIDE_WINDOW_FOLD, height = 760) {
  const regions: ReservedRegion[] = [
    {
      kind: 'division',
      frame: { x: start, y: 0, width: end - start, height },
      occludesContent: false,
    },
  ];
  jest.mocked(useReservedRegions).mockReturnValue(regions);
}

export function resetTestFold() {
  jest.mocked(useReservedRegions).mockReturnValue([]);
}
