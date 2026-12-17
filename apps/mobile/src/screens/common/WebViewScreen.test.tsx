import { Share, StyleSheet } from 'react-native';
import { cleanup, fireEvent, waitFor } from '@testing-library/react-native';

import { WebViewScreen } from './WebViewScreen';
import { track } from '../../analytics';
import { openExternalUrl } from '../../lib/linking';
import { renderWithProviders } from '../../test/test-utils';
import { setTestFold } from '../../test/reservedRegions';
import { setTestWindowSize, WIDE_WINDOW } from '../../test/windowSize';

import type { ReactNode } from 'react';

jest.mock('../../analytics', () => ({
  track: jest.fn(),
}));

jest.mock('../../lib/linking', () => ({
  ...jest.requireActual('../../lib/linking'),
  openExternalUrl: jest.fn(),
}));

jest.mock('@expo/react-native-action-sheet', () => ({
  ActionSheetProvider: ({ children }: { children: ReactNode }) => children,
  useActionSheet: () => ({ showActionSheetWithOptions: jest.fn() }),
}));

const mockFrameLoadAllowed = jest.fn();

jest.mock('react-native-webview', () => ({
  WebView: ({
    style,
    onError,
    onHttpError,
    onLoadEnd,
    onShouldStartLoadWithRequest,
  }: {
    style?: unknown;
    onError?: () => void;
    onHttpError?: (event: { nativeEvent: { statusCode: number } }) => void;
    onLoadEnd?: () => void;
    onShouldStartLoadWithRequest?: (request: { url: string; isTopFrame?: boolean }) => boolean;
  }) => {
    const { View } = jest.requireActual('react-native');

    return (
      <View
        testID="mock-webview"
        onLayout={() => onLoadEnd?.()}
        onResponderEnd={() => onError?.()}
        onTouchEnd={() => onHttpError?.({ nativeEvent: { statusCode: 404 } })}
        onAccessibilityTap={() =>
          onShouldStartLoadWithRequest?.({ url: 'https://attacker.example/phishing' })
        }
        onMagicTap={() =>
          mockFrameLoadAllowed(
            onShouldStartLoadWithRequest?.({
              url: 'https://www.youtube.com/embed/video',
              isTopFrame: false,
            })
          )
        }
        style={style}
      />
    );
  },
}));

describe('WebViewScreen', () => {
  beforeEach(() => {
    jest.clearAllMocks();
  });

  afterEach(() => {
    // Unmount before `jest.setup.ts` resets the window, so the resize does not re-render outside act.
    cleanup();
    jest.restoreAllMocks();
  });

  it('shows a friendly empty state on 404 pages', async () => {
    const navigation = {
      setOptions: jest.fn(),
    };

    const screen = await renderWithProviders(
      <WebViewScreen
        navigation={navigation as never}
        route={
          {
            key: 'SearchWebView',
            name: 'SearchWebView',
            params: { title: '測試頁面', url: 'https://example.com', showOptions: true },
          } as never
        }
      />
    );

    await fireEvent(screen.getByTestId('mock-webview'), 'onTouchEnd');

    expect(screen.getByText('頁面仍在準備中')).toBeTruthy();
  });

  it('does not add a share action when options are hidden', async () => {
    const navigation = {
      setOptions: jest.fn(),
    };

    await renderWithProviders(
      <WebViewScreen
        navigation={navigation as never}
        route={
          {
            key: 'SearchWebView',
            name: 'SearchWebView',
            params: { title: '測試頁面', url: 'https://example.com', showOptions: false },
          } as never
        }
      />
    );

    expect(navigation.setOptions).toHaveBeenLastCalledWith({ title: '測試頁面' });
  });

  it('keeps the web view above the tab bar using the tab safe-area inset', async () => {
    const navigation = {
      setOptions: jest.fn(),
    };

    const screen = await renderWithProviders(
      <WebViewScreen
        navigation={navigation as never}
        route={
          {
            key: 'SearchWebView',
            name: 'SearchWebView',
            params: { title: '測試頁面', url: 'https://example.com', showOptions: true },
          } as never
        }
      />,
      { safeAreaInsets: { bottom: 83 } }
    );

    expect(screen.getByTestId('mock-webview')).toHaveStyle({ marginBottom: 83 });
  });

  it('hides the loading overlay after the web view finishes loading', async () => {
    const navigation = {
      setOptions: jest.fn(),
    };

    const screen = await renderWithProviders(
      <WebViewScreen
        navigation={navigation as never}
        route={
          {
            key: 'SearchWebView',
            name: 'SearchWebView',
            params: { title: '測試頁面', url: 'https://example.com', showOptions: false },
          } as never
        }
      />
    );

    expect(screen.getByText('正在打開書店頁面…')).toBeTruthy();

    await fireEvent(screen.getByTestId('mock-webview'), 'layout');

    expect(screen.queryByText('正在打開書店頁面…')).toBeNull();
  });

  it('shows a friendly error state on web view load errors', async () => {
    const navigation = {
      setOptions: jest.fn(),
    };

    const screen = await renderWithProviders(
      <WebViewScreen
        navigation={navigation as never}
        route={
          {
            key: 'SearchWebView',
            name: 'SearchWebView',
            params: { title: '測試頁面', url: 'https://example.com', showOptions: false },
          } as never
        }
      />
    );

    await fireEvent(screen.getByTestId('mock-webview'), 'responderEnd');

    expect(screen.getByText('未能載入內容')).toBeTruthy();
  });

  it('opens cross-origin HTTPS navigation outside the web view', async () => {
    const navigation = { setOptions: jest.fn() };
    const screen = await renderWithProviders(
      <WebViewScreen
        navigation={navigation as never}
        route={
          {
            key: 'SearchWebView',
            name: 'SearchWebView',
            params: { title: '測試頁面', url: 'https://example.com/book', showOptions: false },
          } as never
        }
      />
    );

    await fireEvent(screen.getByTestId('mock-webview'), 'accessibilityTap');

    expect(openExternalUrl).toHaveBeenCalledWith('https://attacker.example/phishing');
  });

  it('loads cross-origin embedded frames in the page instead of opening them', async () => {
    const screen = await renderWithProviders(
      <WebViewScreen
        navigation={{ setOptions: jest.fn() } as never}
        route={
          {
            key: 'SearchWebView',
            name: 'SearchWebView',
            params: { title: '測試頁面', url: 'https://example.com' },
          } as never
        }
      />
    );

    await fireEvent(screen.getByTestId('mock-webview'), 'magicTap');

    expect(mockFrameLoadAllowed).toHaveBeenCalledWith(true);
    expect(openExternalUrl).not.toHaveBeenCalled();
  });

  it('opens failed pages externally from the error state', async () => {
    const navigation = {
      setOptions: jest.fn(),
    };

    const screen = await renderWithProviders(
      <WebViewScreen
        navigation={navigation as never}
        route={
          {
            key: 'SearchWebView',
            name: 'SearchWebView',
            params: { title: '測試頁面', url: 'https://example.com', showOptions: false },
          } as never
        }
      />
    );

    await fireEvent(screen.getByTestId('mock-webview'), 'responderEnd');
    await fireEvent.press(screen.getByText('在瀏覽器開啟'));

    expect(openExternalUrl).toHaveBeenCalledWith('https://example.com');
  });

  it('adds a share action when options are shown', async () => {
    const navigation = {
      setOptions: jest.fn(),
    };

    await renderWithProviders(
      <WebViewScreen
        navigation={navigation as never}
        route={
          {
            key: 'SearchWebView',
            name: 'SearchWebView',
            params: { title: '測試頁面', url: 'https://example.com', showOptions: true },
          } as never
        }
      />
    );

    expect(navigation.setOptions).toHaveBeenLastCalledWith(
      expect.objectContaining({
        title: '測試頁面',
        headerRight: expect.any(Function),
      })
    );
  });

  it('tracks share taps without falling back when share succeeds', async () => {
    const navigation = {
      setOptions: jest.fn(),
    };
    jest
      .spyOn(Share, 'share')
      .mockResolvedValueOnce({ action: 'sharedAction', activityType: undefined });

    await renderWithProviders(
      <WebViewScreen
        navigation={navigation as never}
        route={
          {
            key: 'SearchWebView',
            name: 'SearchWebView',
            params: { title: '測試頁面', url: 'https://example.com', showOptions: true },
          } as never
        }
      />
    );

    const headerRight = navigation.setOptions.mock.calls.at(-1)?.[0].headerRight as () => ReactNode;
    const header = await renderWithProviders(<>{headerRight()}</>);

    await fireEvent.press(header.getByLabelText('分享'));

    await waitFor(() =>
      expect(Share.share).toHaveBeenCalledWith({
        title: '測試頁面',
        message: 'https://example.com',
        url: 'https://example.com',
      })
    );
    expect(track).toHaveBeenCalledWith('webview_share');
    expect(openExternalUrl).not.toHaveBeenCalled();
  });

  it('tracks share taps and falls back to opening externally when share fails', async () => {
    const navigation = {
      setOptions: jest.fn(),
    };
    jest.spyOn(Share, 'share').mockRejectedValueOnce(new Error('share unavailable'));

    await renderWithProviders(
      <WebViewScreen
        navigation={navigation as never}
        route={
          {
            key: 'SearchWebView',
            name: 'SearchWebView',
            params: { title: '測試頁面', url: 'https://example.com', showOptions: true },
          } as never
        }
      />
    );

    const headerRight = navigation.setOptions.mock.calls.at(-1)?.[0].headerRight as () => ReactNode;
    const header = await renderWithProviders(<>{headerRight()}</>);

    await fireEvent.press(header.getByLabelText('分享'));

    expect(track).toHaveBeenCalledWith('webview_share');
    expect(Share.share).toHaveBeenCalledWith({
      title: '測試頁面',
      message: 'https://example.com',
      url: 'https://example.com',
    });
    await waitFor(() => expect(openExternalUrl).toHaveBeenCalledWith('https://example.com'));
  });

  describe('adaptive layout', () => {
    const renderWebView = (options?: Parameters<typeof renderWithProviders>[1]) =>
      renderWithProviders(
        <WebViewScreen
          navigation={{ setOptions: jest.fn() } as never}
          route={
            {
              key: 'SearchWebView',
              name: 'SearchWebView',
              params: { title: '測試頁面', url: 'https://example.com' },
            } as never
          }
        />,
        options
      );
    const webViewStyle = (screen: Awaited<ReturnType<typeof renderWebView>>) =>
      StyleSheet.flatten(screen.getByTestId('mock-webview').props.style);

    it('keeps the page clear of a side rail', async () => {
      const screen = await renderWebView({ safeAreaInsets: { right: 84 } });

      expect(webViewStyle(screen)).toMatchObject({ marginLeft: 0, marginRight: 84 });
    });

    it('fills a regular-width window when no fold is active', async () => {
      setTestWindowSize(WIDE_WINDOW);
      const screen = await renderWebView();

      expect(StyleSheet.flatten(screen.getByTestId('mock-webview').props.style)).toMatchObject({
        marginLeft: 0,
        marginRight: 0,
      });
    });

    it('keeps the page beside an active fold', async () => {
      setTestWindowSize(WIDE_WINDOW);
      setTestFold();
      const screen = await renderWebView();

      expect(StyleSheet.flatten(screen.getByTestId('mock-webview').props.style)).toMatchObject({
        marginLeft: 0,
        marginRight: 470,
      });
    });
  });
});
