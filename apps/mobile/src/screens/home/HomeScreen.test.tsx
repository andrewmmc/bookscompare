import { useLayoutEffect, useState } from 'react';
import { StyleSheet } from 'react-native';
import { act, cleanup, fireEvent, waitFor, within } from '@testing-library/react-native';

import { HomeScreen } from './HomeScreen';
import { track } from '../../analytics';
import { renderWithProviders } from '../../test/test-utils';
import { setTestFold } from '../../test/reservedRegions';
import { PHONE_WINDOW, setTestWindowSize, WIDE_WINDOW } from '../../test/windowSize';

jest.mock('../../analytics', () => ({
  track: jest.fn(),
}));

const mockResultMounted = jest.fn();

jest.mock('./SearchResultScreen', () => {
  const { Pressable, Text } = jest.requireActual<typeof import('react-native')>('react-native');
  const { useEffect, useLayoutEffect } = jest.requireActual<typeof import('react')>('react');
  return {
    SearchResultScreen: ({
      navigation,
      route,
    }: {
      navigation: {
        navigate: (screen: string, params: object) => void;
        setOptions: (options: object) => void;
      };
      route: { params: object };
    }) => {
      useEffect(() => {
        mockResultMounted();
      }, []);
      // Like the real screen, whose header effect depends on values that change every render.
      useLayoutEffect(() => {
        navigation.setOptions({ headerRight: () => <Text>result-actions</Text> });
      });
      return (
        <Pressable
          testID="search-result-pane"
          onPress={() =>
            navigation.navigate('SearchWebView', {
              title: '博客來 - 書',
              url: 'https://example.com/book',
              showOptions: true,
            })
          }
        >
          <Text>{JSON.stringify(route.params)}</Text>
        </Pressable>
      );
    },
  };
});

jest.mock('react-native-webview', () => {
  const { View } = jest.requireActual<typeof import('react-native')>('react-native');
  return {
    WebView: ({ style }: { style?: object }) => <View testID="mock-webview" style={style} />,
  };
});

describe('HomeScreen', () => {
  beforeEach(() => {
    jest.clearAllMocks();
  });

  // Unmount before `jest.setup.ts` resets the window, so the resize does not re-render outside act.
  afterEach(() => {
    cleanup();
  });

  it('shows title search while defaulting to ISBN search', async () => {
    const navigation = {
      navigate: jest.fn(),
    };

    const screen = await renderWithProviders(
      <HomeScreen navigation={navigation as never} route={{ key: 'Home', name: 'Home' } as never} />
    );

    expect(screen.getByText('書名')).toBeOnTheScreen();
    expect(screen.getByPlaceholderText('ISBN 碼')).toBeOnTheScreen();
    expect(
      screen.getByText(
        '掃描或輸入書本的國際標準書號 (ISBN 碼)，或直接輸入書名，輕鬆找到最心儀的價格！'
      )
    ).toBeOnTheScreen();
  });

  it('navigates to results with a normalized isbn', async () => {
    const navigation = {
      navigate: jest.fn(),
    };

    const screen = await renderWithProviders(
      <HomeScreen navigation={navigation as never} route={{ key: 'Home', name: 'Home' } as never} />
    );

    const input = screen.getByPlaceholderText('ISBN 碼');
    // Native TextInput truncates pasted text before onChangeText receives it.
    const pastedIsbn = '978-1-4028-9462-6'.slice(0, input.props.maxLength);
    await fireEvent.changeText(input, pastedIsbn);
    await fireEvent.press(screen.getByText('搜尋好書價'));

    expect(navigation.navigate).toHaveBeenCalledWith('SearchResult', { isbn: '9781402894626' });
    expect(track).toHaveBeenCalledWith('home_click_search', { isbnLength: 13 });
  });

  it('searches for an ISBN when the keyboard search key is pressed', async () => {
    const navigation = {
      navigate: jest.fn(),
    };

    const screen = await renderWithProviders(
      <HomeScreen navigation={navigation as never} route={{ key: 'Home', name: 'Home' } as never} />
    );

    const input = screen.getByPlaceholderText('ISBN 碼');
    await fireEvent.changeText(input, '978-1-4028-9462-6');
    await fireEvent(input, 'submitEditing');

    expect(navigation.navigate).toHaveBeenCalledWith('SearchResult', { isbn: '9781402894626' });
  });

  it('allows typing the X check digit of an ISBN-10', async () => {
    const navigation = { navigate: jest.fn() };
    const screen = await renderWithProviders(
      <HomeScreen navigation={navigation as never} route={{ key: 'Home', name: 'Home' } as never} />
    );

    const input = screen.getByPlaceholderText('ISBN 碼');
    expect(input.props.inputMode).toBe('text');
    expect(input.props.keyboardType).toBe('default');
    await fireEvent.changeText(input, '080442957x');
    await fireEvent.press(screen.getByText('搜尋好書價'));

    expect(navigation.navigate).toHaveBeenCalledWith('SearchResult', { isbn: '080442957X' });
  });

  it('navigates to results with a trimmed title', async () => {
    const navigation = {
      navigate: jest.fn(),
    };

    const screen = await renderWithProviders(
      <HomeScreen navigation={navigation as never} route={{ key: 'Home', name: 'Home' } as never} />
    );

    await fireEvent.press(screen.getByText('書名'));
    await fireEvent.changeText(screen.getByPlaceholderText('輸入書名'), '  設計中的書  ');
    await fireEvent.press(screen.getByText('搜尋好書價'));

    expect(navigation.navigate).toHaveBeenCalledWith('SearchResult', { title: '設計中的書' });
    expect(track).toHaveBeenCalledWith('home_click_search_title', { titleLength: 5 });
  });

  it('searches for a title when the keyboard search key is pressed', async () => {
    const navigation = {
      navigate: jest.fn(),
    };

    const screen = await renderWithProviders(
      <HomeScreen navigation={navigation as never} route={{ key: 'Home', name: 'Home' } as never} />
    );

    await fireEvent.press(screen.getByText('書名'));
    const input = screen.getByPlaceholderText('輸入書名');
    await fireEvent.changeText(input, '  設計中的書  ');
    await fireEvent(input, 'submitEditing');

    expect(navigation.navigate).toHaveBeenCalledWith('SearchResult', { title: '設計中的書' });
  });

  it('opens the barcode scanner from the camera button', async () => {
    const navigation = {
      navigate: jest.fn(),
    };

    const screen = await renderWithProviders(
      <HomeScreen navigation={navigation as never} route={{ key: 'Home', name: 'Home' } as never} />
    );

    await fireEvent.press(screen.getByLabelText('掃描'));

    expect(track).toHaveBeenCalledWith('home_click_scan');
    expect(navigation.navigate).toHaveBeenCalledWith('BarcodeScanner');
  });

  it('tracks typing and clears the ISBN input', async () => {
    const navigation = {
      navigate: jest.fn(),
    };

    const screen = await renderWithProviders(
      <HomeScreen navigation={navigation as never} route={{ key: 'Home', name: 'Home' } as never} />
    );

    await fireEvent.changeText(screen.getByPlaceholderText('ISBN 碼'), '9781402894626');
    await fireEvent.press(screen.getByLabelText('清除'));

    expect(track).toHaveBeenCalledWith('home_type_isbn');
    expect(screen.getByPlaceholderText('ISBN 碼').props.value).toBe('');
  });

  it('tracks typing and clears the title input', async () => {
    const navigation = {
      navigate: jest.fn(),
    };

    const screen = await renderWithProviders(
      <HomeScreen navigation={navigation as never} route={{ key: 'Home', name: 'Home' } as never} />
    );

    await fireEvent.press(screen.getByText('書名'));
    await fireEvent.changeText(screen.getByPlaceholderText('輸入書名'), '設計中的書');
    await fireEvent.press(screen.getByLabelText('清除'));

    expect(track).toHaveBeenCalledWith('home_change_mode', { mode: 'title' });
    expect(track).toHaveBeenCalledWith('home_type_title');
    expect(screen.getByPlaceholderText('輸入書名').props.value).toBe('');
  });

  it('does not search when the current input is invalid', async () => {
    const navigation = {
      navigate: jest.fn(),
    };

    const screen = await renderWithProviders(
      <HomeScreen navigation={navigation as never} route={{ key: 'Home', name: 'Home' } as never} />
    );

    await fireEvent.changeText(screen.getByPlaceholderText('ISBN 碼'), '123');
    await fireEvent.press(screen.getByText('搜尋好書價'));

    expect(navigation.navigate).not.toHaveBeenCalled();
    expect(track).not.toHaveBeenCalledWith('home_click_search', expect.anything());
  });

  it('preserves input focus when toggling search type', async () => {
    const navigation = {
      navigate: jest.fn(),
    };

    const screen = await renderWithProviders(
      <HomeScreen navigation={navigation as never} route={{ key: 'Home', name: 'Home' } as never} />
    );

    const isbnInput = screen.getByPlaceholderText('ISBN 碼');
    await fireEvent(isbnInput, 'focus');

    expect(isbnInput.props.inputMode).toBe('text');
    expect(isbnInput.props.keyboardType).toBe('default');

    await fireEvent.press(screen.getByText('書名'));

    const titleInput = screen.getByPlaceholderText('輸入書名');
    expect(titleInput.props.autoFocus).toBe(true);
    expect(titleInput.props.inputMode).toBe('text');
    expect(titleInput.props.keyboardType).toBe('default');

    await fireEvent(titleInput, 'focus');
    await fireEvent.press(screen.getByText('ISBN 碼'));

    const nextIsbnInput = screen.getByPlaceholderText('ISBN 碼');
    expect(nextIsbnInput.props.autoFocus).toBe(true);
    expect(nextIsbnInput.props.inputMode).toBe('text');
    expect(nextIsbnInput.props.keyboardType).toBe('default');
  });

  it('does not autofocus the next field after the current one blurs', async () => {
    const navigation = {
      navigate: jest.fn(),
    };

    const screen = await renderWithProviders(
      <HomeScreen navigation={navigation as never} route={{ key: 'Home', name: 'Home' } as never} />
    );

    const isbnInput = screen.getByPlaceholderText('ISBN 碼');
    await fireEvent(isbnInput, 'focus');
    await fireEvent(isbnInput, 'blur');
    await fireEvent.press(screen.getByText('書名'));

    const titleInput = screen.getByPlaceholderText('輸入書名');
    expect(titleInput.props.autoFocus).toBe(false);

    await fireEvent(titleInput, 'focus');
    await fireEvent(titleInput, 'blur');
    await fireEvent.press(screen.getByText('ISBN 碼'));

    const nextIsbnInput = screen.getByPlaceholderText('ISBN 碼');
    expect(nextIsbnInput.props.autoFocus).toBe(false);
  });

  describe('adaptive layout', () => {
    const renderHome = (options?: Parameters<typeof renderWithProviders>[1]) =>
      renderWithProviders(
        <HomeScreen
          navigation={{ navigate: jest.fn(), setOptions: jest.fn() } as never}
          route={{ key: 'Home', name: 'Home' } as never}
        />,
        options
      );
    const contentPadding = (screen: Awaited<ReturnType<typeof renderHome>>) =>
      StyleSheet.flatten(screen.getByTestId('home-scroll').props.contentContainerStyle);

    it('keeps the form clear of a side rail on a phone-width window', async () => {
      const screen = await renderHome({ safeAreaInsets: { right: 84 } });

      expect(contentPadding(screen)).toMatchObject({ paddingLeft: 24, paddingRight: 108 });
    });

    it('keeps the form in the leading pane on a regular-width window', async () => {
      setTestWindowSize(WIDE_WINDOW);
      const screen = await renderHome();

      expect(screen.getByTestId('split-form-pane')).toHaveStyle({ left: 0, width: 450 });
      expect(contentPadding(screen)).toMatchObject({ paddingLeft: 24, paddingRight: 32 });
    });

    it('keeps the form beside an active fold', async () => {
      setTestWindowSize(WIDE_WINDOW);
      setTestFold();
      const screen = await renderHome();

      expect(contentPadding(screen)).toMatchObject({ paddingLeft: 24, paddingRight: 44 });
    });
  });

  describe('split view', () => {
    const createNavigation = (
      routes: { name: string; params?: object }[] = [{ name: 'index' }]
    ) => ({
      navigate: jest.fn(),
      replaceParams: jest.fn(),
      popTo: jest.fn(),
      setOptions: jest.fn(),
      isFocused: jest.fn(() => true),
      getState: jest.fn(() => ({ routes })),
    });
    type SplitNavigation = ReturnType<typeof createNavigation>;
    // Applies `replaceParams` to the route, as the router does.
    function SplitHome({
      navigation,
      initialParams,
    }: {
      navigation: SplitNavigation;
      initialParams: object | undefined;
    }) {
      const [params, setParams] = useState(initialParams);
      useLayoutEffect(() => {
        navigation.replaceParams.mockImplementation((next: object) => setParams(next));
      }, [navigation]);
      return (
        <HomeScreen
          navigation={navigation as never}
          route={{ key: 'index', name: 'index', params } as never}
        />
      );
    }
    const renderSplitHome = (
      navigation: SplitNavigation,
      params?: object,
      options?: Parameters<typeof renderWithProviders>[1]
    ) => renderWithProviders(<SplitHome navigation={navigation} initialParams={params} />, options);

    beforeEach(() => {
      setTestWindowSize(WIDE_WINDOW);
    });

    it('replaces the stack header with a bar in each pane', async () => {
      const navigation = createNavigation();
      const screen = await renderSplitHome(navigation, { isbn: '9781402894626' });

      expect(navigation.setOptions).toHaveBeenCalledWith({ headerShown: false });
      expect(
        within(screen.getByTestId('split-leading-header')).getByText('好書價 BooksCompare')
      ).toBeOnTheScreen();
      const trailingHeader = screen.getByTestId('search-result-pane-header');
      expect(within(trailingHeader).getByText('搜尋結果')).toBeOnTheScreen();
      expect(within(trailingHeader).getByText('result-actions')).toBeOnTheScreen();
      expect(navigation.setOptions).not.toHaveBeenCalledWith(
        expect.objectContaining({ headerRight: expect.anything() })
      );
    });

    it('opens history from the leading pane', async () => {
      const navigation = createNavigation();
      const screen = await renderSplitHome(navigation);

      await fireEvent.press(
        within(screen.getByTestId('split-leading-header')).getByLabelText('搜尋記錄')
      );

      expect(navigation.navigate).toHaveBeenCalledWith('History');
      expect(track).toHaveBeenCalledWith('home_click_history');
    });

    it('shows a placeholder beside the form until a search is made', async () => {
      const screen = await renderSplitHome(createNavigation());

      expect(screen.getByPlaceholderText('ISBN 碼')).toBeOnTheScreen();
      expect(screen.getByText('尚未搜尋')).toBeOnTheScreen();
      expect(screen.queryByTestId('search-result-pane')).not.toBeOnTheScreen();
    });

    it('shows the search beside the form instead of pushing it', async () => {
      const navigation = createNavigation();
      const screen = await renderSplitHome(navigation);

      await fireEvent.changeText(screen.getByPlaceholderText('ISBN 碼'), '978-1-4028-9462-6');
      await fireEvent.press(screen.getByText('搜尋好書價'));

      expect(navigation.replaceParams).toHaveBeenCalledWith({ isbn: '9781402894626' });
      expect(navigation.navigate).not.toHaveBeenCalled();
    });

    it('shows the search beside it in the form, such as one opened from history', async () => {
      const navigation = createNavigation();
      const screen = await renderSplitHome(navigation, { title: '設計' });

      expect(screen.getByDisplayValue('設計')).toBeOnTheScreen();
      expect(screen.getByPlaceholderText('輸入書名')).toBeOnTheScreen();

      await act(() => navigation.replaceParams({ isbn: '9781402894626' }));

      expect(screen.getByDisplayValue('9781402894626')).toBeOnTheScreen();
    });

    it('renders the result for the screen params in the trailing pane', async () => {
      const screen = await renderSplitHome(createNavigation(), { title: '設計' });

      expect(screen.getByTestId('search-result-pane')).toHaveTextContent('{"title":"設計"}');
      expect(screen.queryByText('尚未搜尋')).not.toBeOnTheScreen();
    });

    it('pushes the shown result and restores the stack header when the window narrows', async () => {
      const navigation = createNavigation();
      const screen = await renderSplitHome(navigation, { isbn: '9781402894626' });

      await act(() => setTestWindowSize(PHONE_WINDOW));

      expect(navigation.navigate).toHaveBeenCalledWith('SearchResult', { isbn: '9781402894626' });
      expect(navigation.setOptions).toHaveBeenLastCalledWith({ headerShown: true });
      expect(screen.queryByTestId('search-result-pane')).not.toBeOnTheScreen();
    });

    it('moves a pushed result beside the form when the window widens', async () => {
      setTestWindowSize(PHONE_WINDOW);
      const navigation = createNavigation([
        { name: 'index' },
        { name: 'SearchResult', params: { title: '設計' } },
      ]);
      await renderSplitHome(navigation);

      await act(() => setTestWindowSize(WIDE_WINDOW));

      expect(navigation.popTo).toHaveBeenCalledWith('index', { title: '設計' });
    });

    describe('with a store page open', () => {
      const result = { isbn: '9781402894626' };
      const page = { pageTitle: '博客來 - 書', pageUrl: 'https://example.com/book' };

      it('moves the result beside the page without remounting it', async () => {
        const navigation = createNavigation();
        const screen = await renderSplitHome(navigation, result);
        await fireEvent.changeText(screen.getByPlaceholderText('ISBN 碼'), '978');

        await fireEvent.press(screen.getByTestId('search-result-pane'));

        expect(navigation.replaceParams).toHaveBeenCalledWith({ ...result, ...page });
        expect(navigation.navigate).not.toHaveBeenCalled();
        const resultPane = screen.getByTestId('split-result-pane');
        expect(resultPane).toHaveStyle({ left: 0, width: 450 });
        // Slides over from the trailing pane, while the form stays until it is covered.
        expect(StyleSheet.flatten(resultPane.props.style).transform).toEqual([{ translateX: 450 }]);
        expect(screen.getByTestId('split-form-pane')).toHaveStyle({ left: 0 });
        await waitFor(() =>
          expect(
            screen.getByTestId('split-form-pane', { includeHiddenElements: true })
          ).toHaveStyle({ display: 'none' })
        );
        const pagePane = screen.getByTestId('split-page-pane');
        expect(pagePane).toHaveStyle({ left: 450 });
        expect(within(pagePane).getByText('博客來 - 書')).toBeOnTheScreen();
        expect(within(pagePane).getByTestId('mock-webview')).toBeOnTheScreen();
        expect(mockResultMounted).toHaveBeenCalledTimes(1);
        expect(screen.getByDisplayValue('978', { includeHiddenElements: true })).toBeOnTheScreen();
      });

      it('closes the page from the result pane bar', async () => {
        const navigation = createNavigation();
        const screen = await renderSplitHome(navigation, { ...result, ...page });

        await fireEvent.press(screen.getByLabelText('返回'));

        expect(navigation.replaceParams).toHaveBeenLastCalledWith(result);
        expect(screen.queryByTestId('split-page-pane')).not.toBeOnTheScreen();
        expect(screen.getByTestId('split-result-pane')).toHaveStyle({ left: 450 });
        expect(mockResultMounted).toHaveBeenCalledTimes(1);
      });

      it('keeps the page within its pane and clear of a side rail', async () => {
        const screen = await renderSplitHome(
          createNavigation(),
          { ...result, ...page },
          { safeAreaInsets: { right: 84 } }
        );

        expect(StyleSheet.flatten(screen.getByTestId('mock-webview').props.style)).toMatchObject({
          marginLeft: 8,
          marginRight: 84,
        });
      });

      it('lets the page reach the bottom edge, as the tab bar is in the side rail', async () => {
        const screen = await renderSplitHome(
          createNavigation(),
          { ...result, ...page },
          { safeAreaInsets: { bottom: 20 } }
        );

        expect(StyleSheet.flatten(screen.getByTestId('mock-webview').props.style)).toMatchObject({
          marginBottom: 0,
        });
      });

      it('pushes the result and the page when the window narrows', async () => {
        const navigation = createNavigation();
        await renderSplitHome(navigation, { ...result, ...page });

        await act(() => setTestWindowSize(PHONE_WINDOW));

        expect(navigation.replaceParams).toHaveBeenCalledWith(result);
        expect(navigation.navigate).toHaveBeenNthCalledWith(1, 'SearchResult', result);
        expect(navigation.navigate).toHaveBeenNthCalledWith(2, 'SearchWebView', {
          title: page.pageTitle,
          url: page.pageUrl,
          showOptions: true,
        });
      });

      it('moves a pushed result and page into the panes when the window widens', async () => {
        setTestWindowSize(PHONE_WINDOW);
        const navigation = createNavigation([
          { name: 'index' },
          { name: 'SearchResult', params: result },
          { name: 'SearchWebView', params: { title: page.pageTitle, url: page.pageUrl } },
        ]);
        await renderSplitHome(navigation);

        await act(() => setTestWindowSize(WIDE_WINDOW));

        expect(navigation.popTo).toHaveBeenCalledWith('index', { ...result, ...page });
      });
    });
  });
});
