import { StyleSheet } from 'react-native';

import { AppStartupSkeleton } from './AppStartupSkeleton';
import { setTestFold } from '../test/reservedRegions';
import { renderWithProviders } from '../test/test-utils';
import { setTestWindowSize, WIDE_WINDOW } from '../test/windowSize';

describe('AppStartupSkeleton', () => {
  const contentPadding = async (options?: Parameters<typeof renderWithProviders>[1]) => {
    const screen = await renderWithProviders(<AppStartupSkeleton />, options);
    return StyleSheet.flatten(screen.getByTestId('app-startup-skeleton').props.style);
  };

  it('keeps content clear of a side rail on a phone-width window', async () => {
    expect(await contentPadding({ safeAreaInsets: { left: 84 } })).toMatchObject({
      paddingLeft: 108,
      paddingRight: 24,
    });
  });

  it('centres content at a readable width on a regular-width window', async () => {
    setTestWindowSize(WIDE_WINDOW);

    expect(await contentPadding()).toMatchObject({ paddingLeft: 154, paddingRight: 154 });
  });

  it('keeps content beside an active fold', async () => {
    setTestWindowSize(WIDE_WINDOW);
    setTestFold();

    expect(await contentPadding()).toMatchObject({ paddingLeft: 24, paddingRight: 494 });
  });
});
