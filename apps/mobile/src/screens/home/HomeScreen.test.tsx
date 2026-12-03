import { StyleSheet } from 'react-native';
import { fireEvent } from '@testing-library/react-native';

import { HomeScreen } from './HomeScreen';
import { track } from '../../analytics';
import { renderWithProviders } from '../../test/test-utils';
import { setTestFold } from '../../test/reservedRegions';
import { setTestWindowSize, WIDE_WINDOW } from '../../test/windowSize';

jest.mock('../../analytics', () => ({
  track: jest.fn(),
}));

describe('HomeScreen', () => {
  beforeEach(() => {
    jest.clearAllMocks();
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
          navigation={{ navigate: jest.fn() } as never}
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

    it('centres the form at a readable width on a regular-width window', async () => {
      setTestWindowSize(WIDE_WINDOW);
      const screen = await renderHome();

      expect(contentPadding(screen)).toMatchObject({ paddingLeft: 154, paddingRight: 154 });
    });

    it('keeps the form beside an active fold', async () => {
      setTestWindowSize(WIDE_WINDOW);
      setTestFold();
      const screen = await renderHome();

      expect(contentPadding(screen)).toMatchObject({ paddingLeft: 24, paddingRight: 494 });
    });
  });
});
