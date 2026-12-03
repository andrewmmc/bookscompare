import { StyleSheet } from 'react-native';
import { fireEvent } from '@testing-library/react-native';

import { AboutScreen } from './AboutScreen';
import { openExternalUrl } from '../../lib/linking';
import { renderWithProviders } from '../../test/test-utils';
import { setTestFold } from '../../test/reservedRegions';
import { setTestWindowSize, WIDE_WINDOW } from '../../test/windowSize';

import type { Preferences } from '../../lib/preferences';

jest.mock('../../lib/linking', () => ({
  openExternalUrl: jest.fn(),
}));

const mockUpdatePreference = jest.fn();
const mockGetPreferences = jest.fn<Preferences, []>(() => ({
  openLinksIn: 'app',
  themeMode: 'system',
  preferredSources: [],
  preferredBookTypes: [],
  icloudSyncEnabled: true,
}));

jest.mock('../../lib/preferences', () => ({
  usePreferences: () => mockGetPreferences(),
  updatePreference: (...args: unknown[]) => mockUpdatePreference(...args),
}));

describe('AboutScreen', () => {
  beforeEach(() => {
    jest.mocked(openExternalUrl).mockReset();
    mockUpdatePreference.mockReset();
    mockGetPreferences.mockReturnValue({
      openLinksIn: 'app',
      themeMode: 'system',
      preferredSources: [],
      preferredBookTypes: [],
      icloudSyncEnabled: true,
    });
  });

  it('opens in-app links in the webview screen when preference is app', async () => {
    const navigation = {
      navigate: jest.fn(),
    };

    const screen = await renderWithProviders(
      <AboutScreen
        navigation={navigation as never}
        route={{ key: 'About', name: 'About' } as never}
      />
    );

    await fireEvent.press(screen.getByText('使用條款及私隱政策'));

    expect(navigation.navigate).toHaveBeenCalledWith('AboutWebView', {
      title: '使用條款及私隱政策',
      url: 'https://bookscompare.mmc.dev/privacy?embed=1',
    });
  });

  it('opens links externally when preference is browser', async () => {
    mockGetPreferences.mockReturnValue({
      openLinksIn: 'browser',
      themeMode: 'system',
      preferredSources: [],
      preferredBookTypes: [],
      icloudSyncEnabled: true,
    });

    const navigation = {
      navigate: jest.fn(),
    };

    const screen = await renderWithProviders(
      <AboutScreen
        navigation={navigation as never}
        route={{ key: 'About', name: 'About' } as never}
      />
    );

    await fireEvent.press(screen.getByText('提交意見'));

    expect(navigation.navigate).not.toHaveBeenCalled();
    expect(openExternalUrl).toHaveBeenCalledWith(
      'https://github.com/andrewmmc/bookscompare/issues'
    );
  });

  it('navigates to settings screen', async () => {
    const navigation = {
      navigate: jest.fn(),
    };

    const screen = await renderWithProviders(
      <AboutScreen
        navigation={navigation as never}
        route={{ key: 'About', name: 'About' } as never}
      />
    );

    await fireEvent.press(screen.getByText('設定'));

    expect(navigation.navigate).toHaveBeenCalledWith('Settings');
  });

  describe('adaptive layout', () => {
    const contentPadding = async () => {
      const screen = await renderWithProviders(
        <AboutScreen
          navigation={{ navigate: jest.fn() } as never}
          route={{ key: 'About', name: 'About' } as never}
        />
      );
      return StyleSheet.flatten(screen.getByTestId('about-scroll').props.contentContainerStyle);
    };

    it('centres content at a readable width on a regular-width window', async () => {
      setTestWindowSize(WIDE_WINDOW);

      expect(await contentPadding()).toMatchObject({ paddingLeft: 130, paddingRight: 130 });
    });

    it('keeps content beside an active fold', async () => {
      setTestWindowSize(WIDE_WINDOW);
      setTestFold();

      expect(await contentPadding()).toMatchObject({ paddingLeft: 0, paddingRight: 470 });
    });
  });
});
